import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../auth/jwt_authorizer.dart';
import '../auth/jwt_validator.dart';
import '../dependency_injector/bindings.dart';
import '../dependency_injector/injection_scope.dart';
import '../dependency_injector/server_injection.dart';
import '../exceptions/bad_request_exception.dart';
import '../exceptions/http_status_exception.dart';
import '../exceptions/method_not_allowed_exception.dart';
import '../exceptions/not_found_exception.dart';
import '../http/problem_details.dart';
import '../http/request_context.dart';
import '../http/request_limits.dart';
import '../http/response.dart';
import '../logging/ratel_logger.dart';
import '../middleware/jwt_auth_middleware.dart';
import '../middleware/middleware.dart';
import '../middleware/next.dart';
import '../routing/route_match.dart';
import '../routing/router.dart';
import '../routing/socket_route.dart';
import 'error_handler.dart';
import 'ratel_registry.dart';

class RatelServer {
  final int port;

  final String? jwtKey;

  final bool allowUnauthenticated;

  final Bindings? bindings;

  final SecurityContext? securityContext;

  final List<Middleware> middlewares;

  final Future<void> Function()? onStartup;

  final Future<void> Function()? onShutdown;

  final bool gzip;

  final Duration? idleTimeout;

  final bool shared;

  final RatelRegistry registry;

  final RequestLimits limits;

  final ErrorHandler? onError;

  final bool logToConsole;

  late ServerInjection _injection;
  HttpServer? _server;
  Router? _router;
  final List<StreamSubscription<ProcessSignal>> _signalSubs = [];
  Future<void>? _stopping;
  bool _isStarting = false;
  int _errorCounter = 0;

  RatelServer({
    this.port = 8080,
    this.jwtKey,
    this.allowUnauthenticated = false,
    this.bindings,
    this.securityContext,
    this.middlewares = const [],
    this.onStartup,
    this.onShutdown,
    this.gzip = true,
    this.idleTimeout,
    this.onError,
    this.shared = false,
    this.logToConsole = true,
    RatelRegistry? registry,
    int maxRequestBodyBytes = RequestLimits.defaultBytes,
    int maxBodyDrainBytes = RequestLimits.defaultBytes,
  })  : registry = registry ?? RatelRegistry.installed(),
        limits = RequestLimits(
          maxRequestBodyBytes: maxRequestBodyBytes,
          maxBodyDrainBytes: maxBodyDrainBytes,
        ) {
    if (jwtKey?.isEmpty ?? false) {
      throw ArgumentError.value(
        jwtKey,
        'jwtKey',
        'must not be empty, because a token signed with an empty key would '
            'pass',
      );
    }
    _injection = ServerInjection.of(this, this.registry.manifest, bindings);
  }

  int? get boundPort => _server?.port;

  Future<void> startServer() async {
    if (_isStarting || _server != null && _stopping == null) {
      throw StateError(
        'This RatelServer is already running. Call stop() before starting it '
        'again.',
      );
    }
    if (logToConsole) RatelLogger.attachConsole();
    final injection = _injection = _injection.started();
    _stopping = null;
    _isStarting = true;
    try {
      await _start(injection);
    } catch (_) {
      injection.release();
      rethrow;
    } finally {
      _isStarting = false;
    }
  }

  Future<void> _start(ServerInjection injection) async {
    await injection.scope.run(() async => onStartup?.call());
    injection.verify();
    _requireAuthenticator();

    final jwtValidator = jwtKey != null ? JwtValidator(jwtKey!) : null;
    final server = securityContext != null
        ? await HttpServer.bindSecure(
            InternetAddress.anyIPv4,
            port,
            securityContext!,
            shared: shared,
          )
        : await HttpServer.bind(InternetAddress.anyIPv4, port, shared: shared);
    _server = server;
    _stopping = null;
    server.autoCompress = gzip;
    if (idleTimeout != null) {
      server.idleTimeout = idleTimeout!;
    }

    if (securityContext == null && jwtKey != null) {
      RatelLogger.instance.warning(
        'Server is running over plain HTTP while JWT auth is enabled; bearer '
        'tokens will travel in cleartext. Provide a SecurityContext or '
        'terminate TLS at a trusted proxy.',
      );
    }

    _installSignalHandlers();
    _router = Router(registry.routes);

    final chain = <Middleware>[
      ...middlewares,
      if (jwtValidator != null) JwtAuthMiddleware.create(jwtValidator),
    ];

    unawaited(_serve(server, chain, jwtValidator, injection.scope));
  }

  void _requireAuthenticator() {
    if (jwtKey != null) return;
    final exposed = [
      for (final route in registry.routes)
        if (route.isProtected) '${route.method} ${route.path}',
      for (final socket in registry.sockets.values)
        if (socket.isProtected) 'socket ${socket.path}',
    ].join(', ');
    if (exposed.isEmpty) return;
    if (allowUnauthenticated) {
      RatelLogger.instance.warning(
        'Serving @Protected endpoints without Ratel\'s JWT check because '
        'allowUnauthenticated is set: $exposed.',
      );
      return;
    }
    throw StateError(
      'RatelServer has no jwtKey, so nothing authenticates these @Protected '
      'endpoints: $exposed. Pass jwtKey to require a bearer token on them, or '
      'allowUnauthenticated: true to serve them without authentication, for '
      'example behind a gateway that authenticates.',
    );
  }

  Future<void> stop({bool force = false}) =>
      _stopping ??= _shutdown(force: force);

  Future<void> _shutdown({required bool force}) async {
    final injection = _injection;
    final server = _server;
    final signalSubs = [..._signalSubs];
    _signalSubs.clear();
    if (!_isStarting) injection.release();
    for (final sub in signalSubs) {
      await sub.cancel();
    }
    await server?.close(force: force);
    if (identical(_server, server)) _server = null;
    await injection.scope.run(() async => onShutdown?.call());
  }

  Future<void> _serve(
    HttpServer server,
    List<Middleware> chain,
    JwtValidator? jwtValidator,
    InjectionScope scope,
  ) async {
    await for (final request in server) {
      unawaited(scope.run(
        () => WebSocketTransformer.isUpgradeRequest(request)
            ? _upgrade(request, jwtValidator)
            : _dispatch(request, chain),
      ));
    }
  }

  Future<void> _dispatch(HttpRequest request, List<Middleware> chain) async {
    try {
      await _handleRequest(request, chain);
    } catch (e, stackTrace) {
      RatelLogger.instance.severe('Failed to handle request', e, stackTrace);
    }
  }

  Future<void> _upgrade(HttpRequest request, JwtValidator? jwtValidator) async {
    final route = registry.socketFor(request.uri.path);
    if (route == null) {
      await _refuse(request, ProblemDetails.of(const NotFoundException()));
      return;
    }
    final ctx = RequestContext(request, registry: registry, limits: limits);
    try {
      final refusal = await _authorizeSocket(route, ctx, jwtValidator);
      if (refusal != null) {
        await _refuse(request, refusal);
        return;
      }
      final socket = await WebSocketTransformer.upgrade(request);
      await route.handler(socket, ctx);
    } catch (e, stackTrace) {
      RatelLogger.instance
          .severe('Failed to handle a socket upgrade', e, stackTrace);
    }
  }

  Future<void> _refuse(HttpRequest request, Response refusal) {
    request.response.persistentConnection = false;
    return refusal.send(request.response);
  }

  Future<Response?> _authorizeSocket(
    SocketRoute route,
    RequestContext ctx,
    JwtValidator? jwtValidator,
  ) async {
    if (!route.isProtected) return null;
    if (jwtValidator == null) {
      if (allowUnauthenticated) return null;
      final correlationId = _nextCorrelationId();
      RatelLogger.instance.severe(
        'Refused socket ${route.path} [$correlationId]: it is @Protected and '
        'RatelServer has no jwtKey',
      );
      return ProblemDetails.internal(correlationId);
    }
    try {
      final claims = await JwtAuthorizer.claims(jwtValidator, ctx.request);
      ctx.claims = claims;
      JwtAuthorizer.requireRoles(claims, route.requiredRoles);
      return null;
    } on HttpStatusException catch (e) {
      return ProblemDetails.of(e);
    }
  }

  Future<void> _handleRequest(
    HttpRequest request,
    List<Middleware> chain,
  ) async {
    final ctx = RequestContext(request, registry: registry, limits: limits);
    final routingError = _matchRoute(ctx);
    final response = await _runChain(ctx, chain, routingError);
    final includeBody = ctx.method != 'HEAD';
    try {
      await response.send(
        request.response,
        includeBody: includeBody,
        codecs: registry.codecs,
      );
    } on JsonUnsupportedObjectError catch (e, stackTrace) {
      final correlationId = _logUnhandled(ctx, e.cause ?? e, stackTrace);
      await ProblemDetails.replacing(response, correlationId)
          .send(request.response, includeBody: includeBody);
    }
  }

  BadRequestException? _matchRoute(RequestContext ctx) {
    try {
      final match =
          _router!.match(ctx.method, ctx.path) ?? _getRouteForHead(ctx);
      if (match != null) {
        ctx.route = match.route;
        ctx.pathParams = match.params;
      }
      return null;
    } on BadRequestException catch (e) {
      return e;
    }
  }

  RouteMatch? _getRouteForHead(RequestContext ctx) {
    if (ctx.method != 'HEAD') return null;
    return _router!.match('GET', ctx.path);
  }

  Future<Response> _runChain(
    RequestContext ctx,
    List<Middleware> chain,
    BadRequestException? routingError,
  ) {
    var next = _answering(ctx, () => _terminal(ctx, routingError));
    for (final middleware in chain.reversed) {
      final downstream = next;
      next = _answering(ctx, () => middleware(ctx, downstream));
    }
    return next();
  }

  Next _answering(RequestContext ctx, Next step) {
    return () async {
      try {
        return await step();
      } on HttpStatusException catch (e) {
        return ProblemDetails.of(e);
      } catch (e, stackTrace) {
        final correlationId = _logUnhandled(ctx, e, stackTrace);
        return await _handleError(e, stackTrace, ctx) ??
            ProblemDetails.internal(correlationId);
      }
    };
  }

  String _logUnhandled(
    RequestContext ctx,
    Object error,
    StackTrace stackTrace,
  ) {
    final correlationId = _nextCorrelationId();
    RatelLogger.instance.severe(
      'Unhandled error [$correlationId] ${ctx.method} ${ctx.path}',
      error,
      stackTrace,
    );
    return correlationId;
  }

  Future<Response?> _handleError(
    Object error,
    StackTrace stackTrace,
    RequestContext ctx,
  ) async {
    final hook = onError;
    if (hook == null) return null;
    try {
      return await hook(error, stackTrace, ctx);
    } catch (hookError, hookStack) {
      RatelLogger.instance.severe('onError hook threw', hookError, hookStack);
      return null;
    }
  }

  Future<Response> _terminal(
    RequestContext ctx,
    BadRequestException? routingError,
  ) async {
    if (routingError != null) throw routingError;
    final route = ctx.route;
    if (route == null) {
      final allowed = _router!.allowedMethods(ctx.path);
      if (allowed.isNotEmpty) {
        throw MethodNotAllowedException(allowed);
      }
      throw const NotFoundException();
    }
    final result = await route.handler(ctx);
    return Response.from(result);
  }

  void _installSignalHandlers() {
    void handle(ProcessSignal signal) {
      _signalSubs.add(signal.watch().listen((_) async {
        RatelLogger.instance.info('Received $signal, shutting down');
        await stop();
      }));
    }

    handle(ProcessSignal.sigint);
    if (!Platform.isWindows) {
      handle(ProcessSignal.sigterm);
    }
  }

  String _nextCorrelationId() {
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$stamp-${_errorCounter++}';
  }
}
