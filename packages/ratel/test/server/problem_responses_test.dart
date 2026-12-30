import 'dart:convert';
import 'dart:io';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/codecs/booking_codec.dart';
import '../support/fixtures/definitions/booking_controller_definition.dart';
import '../support/fixtures/definitions/boom_controller_definition.dart';
import '../support/fixtures/definitions/guarded_chat_controller_definition.dart';
import '../support/fixtures/definitions/secured_api_controller_definition.dart';

void main() {
  RatelServer build({
    List<Middleware> middlewares = const [],
    ErrorHandler? onError,
  }) =>
      RatelServer(
        port: 0,
        jwtKey: 'secret',
        logToConsole: false,
        maxRequestBodyBytes: 64,
        middlewares: middlewares,
        onError: onError,
        registry: RatelRegistry.fromManifest(
          const RatelManifest(
            controllers: [
              BookingControllerDefinition.value,
              BoomControllerDefinition.value,
              GuardedChatControllerDefinition.value,
              SecuredApiControllerDefinition.value,
            ],
            jsonCodecs: [BookingCodec.definition],
          ),
        ),
      );

  final server = build();
  final limited =
      build(middlewares: [RateLimitMiddleware.create(maxRequests: 0)]);
  final hooked = build(
    onError: (error, stackTrace, ctx) =>
        Response.json(statusCode: 503, data: {'handled': true}),
  );
  final client = HttpClient();
  final userToken = JWT({'sub': 'u1'})
      .sign(SecretKey('secret'), expiresIn: const Duration(hours: 1));

  setUpAll(() => Future.wait([
        server.startServer(),
        limited.startServer(),
        hooked.startServer(),
      ]));

  tearDownAll(() async {
    client.close(force: true);
    for (final running in [server, limited, hooked]) {
      await running.stop(force: true);
    }
  });

  Future<(HttpClientResponse, Map<String, dynamic>)> send(
    String method,
    String path, {
    RatelServer? to,
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${(to ?? server).boundPort}$path'),
    );
    headers.forEach(request.headers.set);
    if (body != null) request.write(body);
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    return (response, jsonDecode(text) as Map<String, dynamic>);
  }

  Future<void> expectProblem(
    Future<(HttpClientResponse, Map<String, dynamic>)> exchange,
    int status,
    String title, {
    String? detail,
    List<Map<String, String>>? errors,
  }) async {
    final (response, body) = await exchange;
    expect(response.statusCode, status);
    expect(
      response.headers.value('content-type'),
      'application/problem+json; charset=utf-8',
    );
    expect(body, {
      'type': 'about:blank',
      'title': title,
      'status': status,
      if (detail != null) 'detail': detail,
      if (errors != null) 'errors': errors,
    });
  }

  const json = {'content-type': 'application/json'};
  const upgrade = {
    'connection': 'Upgrade',
    'upgrade': 'websocket',
    'sec-websocket-version': '13',
    'sec-websocket-key': 'dGhlIHNhbXBsZSBub25jZQ==',
  };

  test('a 400 with field errors', () async {
    await expectProblem(
      send('POST', '/bookings/taken'),
      400,
      'Bad Request',
      detail: 'Request validation failed',
      errors: [
        {'field': 'code', 'rule': 'unique', 'message': 'is already taken'},
      ],
    );
  });

  test('a 400 for a body that is not JSON', () async {
    await expectProblem(
      send('PUT', '/bookings/1', headers: json, body: '{'),
      400,
      'Bad Request',
      detail: 'Request body is not valid JSON',
    );
  });

  test('a 401 and a 403 from a protected route', () async {
    await expectProblem(
      send('GET', '/secure'),
      401,
      'Unauthorized',
      detail: 'Invalid or missing token',
    );
    await expectProblem(
      send('GET', '/admin', headers: {'authorization': 'Bearer $userToken'}),
      403,
      'Forbidden',
      detail: 'Insufficient role',
    );
  });

  test('a 404 and a 405 from the router', () async {
    await expectProblem(send('GET', '/nope'), 404, 'Not Found');
    await expectProblem(
      send('DELETE', '/public'),
      405,
      'Method Not Allowed',
    );
  });

  test('a 413 for an oversized body', () async {
    await expectProblem(
      send('PUT', '/bookings/1', headers: json, body: 'x' * 100),
      413,
      'Payload Too Large',
      detail: 'Request body exceeds the limit of 64 bytes',
    );
  });

  test('a 429 from the rate limiter', () async {
    await send('GET', '/public', to: limited);
    final exchange = send('GET', '/public', to: limited);
    await expectProblem(exchange, 429, 'Too Many Requests');
    expect((await exchange).$1.headers.value('retry-after'), isNotNull);
  });

  test('a 500 that keeps the exception text to itself', () async {
    final (response, body) = await send('GET', '/boom');
    expect(response.statusCode, 500);
    expect(
      response.headers.value('content-type'),
      'application/problem+json; charset=utf-8',
    );
    expect(body, {
      'type': 'about:blank',
      'title': 'Internal Server Error',
      'status': 500,
      'correlationId': isNotEmpty,
    });
  });

  test('a refused socket upgrade', () async {
    await expectProblem(
      send('GET', '/ws/member', headers: upgrade),
      401,
      'Unauthorized',
      detail: 'Invalid or missing token',
    );
    await expectProblem(
      send(
        'GET',
        '/ws/admin',
        headers: {...upgrade, 'authorization': 'Bearer $userToken'},
      ),
      403,
      'Forbidden',
      detail: 'Insufficient role',
    );
    await expectProblem(
      send('GET', '/ws/nope', headers: upgrade),
      404,
      'Not Found',
    );
  });

  test('a refused socket upgrade tells the client the connection closes',
      () async {
    for (final path in ['/ws/member', '/ws/nope']) {
      final (response, _) = await send('GET', path, headers: upgrade);
      expect(response.persistentConnection, isFalse, reason: path);
    }
  });

  test('onError still answers with its own response', () async {
    final (response, body) = await send('GET', '/boom', to: hooked);
    expect(response.statusCode, 503);
    expect(
      response.headers.value('content-type'),
      'application/json; charset=utf-8',
    );
    expect(body, {'handled': true});
  });
}
