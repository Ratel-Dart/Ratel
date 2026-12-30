import 'dart:convert';
import 'dart:io';

import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/codecs/booking_codec.dart';
import '../support/fixtures/definitions/booking_controller_definition.dart';
import '../support/fixtures/definitions/secured_api_controller_definition.dart';

void main() {
  final server = RatelServer(
    port: 0,
    jwtKey: 'secret',
    logToConsole: false,
    middlewares: [
      CorsMiddleware.create(allowedOrigins: ['https://a.example']),
    ],
    registry: RatelRegistry.fromManifest(
      const RatelManifest(
        controllers: [
          BookingControllerDefinition.value,
          SecuredApiControllerDefinition.value,
        ],
        jsonCodecs: [BookingCodec.definition],
      ),
    ),
  );
  final client = HttpClient();

  setUpAll(server.startServer);

  tearDownAll(() async {
    client.close(force: true);
    await server.stop(force: true);
  });

  Future<(HttpClientResponse, Map<String, dynamic>)> send(
    String path,
    String header,
    List<String> values,
  ) async {
    final request = await client.getUrl(
      Uri.parse('http://127.0.0.1:${server.boundPort}$path'),
    );
    request.headers.noFolding(header);
    for (final value in values) {
      request.headers.add(header, value);
    }
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    return (response, jsonDecode(text) as Map<String, dynamic>);
  }

  test('reaches a @Header parameter as one list', () async {
    final (response, body) = await send('/bookings', 'X-Team', ['RED', 'BLUE']);
    expect(response.statusCode, 200);
    expect(body['team'], 'RED, BLUE');
  });

  test('is checked as a whole', () async {
    final (response, body) = await send('/bookings', 'X-Team', ['RED', 'blue']);
    expect(response.statusCode, 400);
    expect(body['errors'], [
      {'field': 'X-Team', 'rule': 'uppercase', 'message': 'must shout'},
    ]);
  });

  test('does not authenticate a request', () async {
    final (response, _) =
        await send('/secure', 'authorization', ['Bearer a', 'Bearer b']);
    expect(response.statusCode, 401);
  });

  test('matches no allowed origin', () async {
    final (response, _) = await send(
      '/bookings',
      'origin',
      ['https://a.example', 'https://b.example'],
    );
    expect(response.statusCode, 200);
    expect(response.headers['access-control-allow-origin'], isNull);
  });
}
