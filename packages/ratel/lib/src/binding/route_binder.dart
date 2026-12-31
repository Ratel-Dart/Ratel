import '../dependency_injector/injection_scope.dart';
import '../dependency_injector/server_injection.dart';
import '../routing/parameter_location.dart';
import '../routing/route.dart';
import '../routing/route_parameter.dart';
import '../runtime/controller_definition.dart';
import '../server/ratel_registry.dart';
import 'argument_resolver.dart';

final class RouteBinder {
  RouteBinder(this.registry);

  final RatelRegistry registry;

  late final InjectionScope _standalone =
      ServerInjection.of(this, registry.manifest).scope;

  InjectionScope get _injection => InjectionScope.current ?? _standalone;

  void bind<C extends Object>(ControllerDefinition<C> definition) {
    final type = definition.type;

    for (final route in definition.routes) {
      registry.register(Route(
        path: route.path,
        method: route.method,
        isProtected: route.isProtected,
        requiredRoles: route.requiredRoles,
        parameters: [
          for (final parameter in route.parameters)
            if (_isRequestParameter(parameter)) parameter,
        ],
        bodyType: _bodyType(route.parameters),
        handler: (ctx) async {
          final arguments = await ArgumentResolver.resolve(
            route.parameters,
            ctx,
            registry.codecs,
          );
          return await route.invoke(
            _injection.controller(type) as C,
            arguments,
          );
        },
      ));
    }

    for (final socket in definition.sockets) {
      registry.registerSocket(
        socket.path,
        (webSocket, ctx) async {
          final arguments = ArgumentResolver.resolveSocket(
            socket.parameters,
            webSocket,
            ctx,
          );
          await socket.invoke(
            _injection.controller(type) as C,
            arguments,
          );
        },
        isProtected: socket.isProtected,
        requiredRoles: socket.requiredRoles,
      );
    }
  }

  static bool _isRequestParameter(RouteParameter parameter) =>
      switch (parameter.location) {
        ParameterLocation.path ||
        ParameterLocation.query ||
        ParameterLocation.header ||
        ParameterLocation.cookie =>
          true,
        _ => false,
      };

  static String? _bodyType(List<RouteParameter> parameters) {
    for (final parameter in parameters) {
      if (parameter.location == ParameterLocation.body) {
        return parameter.type.toString();
      }
    }
    return null;
  }
}
