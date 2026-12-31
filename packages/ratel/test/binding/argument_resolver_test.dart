import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/codecs/booking_codec.dart';
import '../support/fixtures/codecs/seat_codec.dart';
import '../support/fixtures/codecs/ticket_codec.dart';
import '../support/fixtures/definitions/booking_controller_definition.dart';
import '../support/fixtures/definitions/strict_input_controller_definition.dart';
import '../support/fixtures/models/archive_status.dart';
import '../support/fixtures/models/booking.dart';
import '../support/fixtures/models/seat.dart';
import '../support/http_probe.dart';

void main() {
  late RatelServer server;
  late HttpProbe probe;

  setUpAll(() async {
    server = RatelServer(
      port: 0,
      registry: RatelRegistry.fromManifest(
        const RatelManifest(
          controllers: [
            StrictInputControllerDefinition.value,
            BookingControllerDefinition.value,
          ],
          jsonCodecs: [
            TicketCodec.definition,
            SeatCodec.definition,
            BookingCodec.definition,
          ],
        ),
      ),
    );
    await server.startServer();
    probe = HttpProbe(server.boundPort!);
  });

  tearDownAll(() => server.stop(force: true));

  void expectRejected(
    (int, String) response,
    List<(String field, String rule, String message)> errors,
  ) {
    final (status, body) = response;
    expect(status, 400);
    expect(jsonDecode(body)['errors'], [
      for (final (field, rule, message) in errors)
        {'field': field, 'rule': rule, 'message': message},
    ]);
  }

  Future<(int, String)> sendJson(String method, String path, String body) =>
      probe.send(
        method,
        path,
        headers: {'content-type': 'application/json'},
        body: utf8.encode(body),
      );

  group('a missing required parameter', () {
    test('answers 400 naming a query parameter', () async {
      expectRejected(
        await probe.send('GET', '/search'),
        [('q', 'required', 'is required')],
      );
    });

    test('answers 400 naming a header parameter', () async {
      expectRejected(
        await probe.send('GET', '/traced'),
        [('X-Trace', 'required', 'is required')],
      );
    });

    test('answers 400 naming a cookie parameter', () async {
      expectRejected(
        await probe.send('GET', '/session'),
        [('session', 'required', 'is required')],
      );
    });

    test('still binds the parameter when it is present', () async {
      final (status, body) = await probe.send(
        'GET',
        '/session',
        cookies: [Cookie('session', 's1')],
      );
      expect(status, 200);
      expect(jsonDecode(body), {'session': 's1'});
    });
  });

  test('an enum parameter is read by name and refuses any other', () async {
    final archive = RatelServer(
      port: 0,
      registry: RatelRegistry.fromManifest(
        RatelManifest(
          controllers: [
            ControllerDefinition<Object>(
              create: Object.new,
              routes: [
                RouteDefinition<Object>(
                  method: 'GET',
                  path: '/archive/:status',
                  parameters: const [
                    RouteParameter(
                      name: 'status',
                      location: ParameterLocation.path,
                      type: ArchiveStatus,
                      isRequired: true,
                      enumValues: ArchiveStatus.values,
                    ),
                  ],
                  invoke: (controller, arguments) =>
                      '${(arguments.single as ArchiveStatus).index}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await archive.startServer();
    addTearDown(() => archive.stop(force: true));
    final client = HttpProbe(archive.boundPort!);

    expect(await client.send('GET', '/archive/archived'), (200, '1'));
    expectRejected(
      await client.send('GET', '/archive/Archived'),
      [('status', 'type', 'must be one of active, archived')],
    );
    expectRejected(
      await client.send('GET', '/archive/%20'),
      [('status', 'required', 'is required')],
    );
  });

  group('the constraints of a parameter', () {
    test('let good values and missing optional ones through', () async {
      final (status, body) = await probe.send(
        'GET',
        '/bookings?limit=100',
        headers: {'X-Team': 'RED'},
      );
      expect(status, 200);
      expect(jsonDecode(body), {
        'limit': 100,
        'price': null,
        'team': 'RED',
        'session': null,
      });
    });

    test('answer 400 with every bad parameter', () async {
      expectRejected(
        await probe.send(
          'GET',
          '/bookings?limit=0&price=cheap',
          headers: {'X-Team': 'red'},
          cookies: [Cookie('session', 'abc')],
        ),
        [
          ('limit', 'min', 'must be at least 1'),
          ('price', 'type', 'must be a number'),
          ('X-Team', 'uppercase', 'must shout'),
          ('session', 'size', 'size must be at least 4'),
        ],
      );
    });

    test('skip a blank value, which counts as a missing one', () async {
      final (status, body) = await probe.send('GET', '/bookings?limit=&price=');
      expect(status, 200);
      expect(jsonDecode(body), containsPair('limit', null));
      expect(jsonDecode(body), containsPair('price', null));
    });

    test('are reported together with the errors of the body', () async {
      expectRejected(
        await sendJson(
          'PUT',
          '/bookings/0',
          '{"code":"x","seats":[{"row":1,"label":"A"},{"row":"x"}]}',
        ),
        [
          ('id', 'min', 'must be at least 1'),
          ('code', 'uppercase', 'must be in upper case'),
          ('code', 'size', 'size must be at least 2'),
          ('seats[1].row', 'type', 'must be an integer'),
          ('seats[1].label', 'required', 'is required'),
        ],
      );
    });

    test('are reported next to a body its class refuses', () async {
      final strict = RatelServer(
        port: 0,
        registry: RatelRegistry.fromManifest(
          RatelManifest(
            controllers: const [BookingControllerDefinition.value],
            jsonCodecs: [
              JsonCodecDefinition<Booking>(
                encode: BookingCodec.definition.encode,
                decode: (fields) => throw ArgumentError('closed'),
              ),
            ],
          ),
        ),
      );
      await strict.startServer();
      addTearDown(() => strict.stop(force: true));
      final (status, body) =
          await HttpProbe(strict.boundPort!).send('PUT', '/bookings/0');
      expect(status, 400);
      expect(jsonDecode(body), {
        'type': 'about:blank',
        'title': 'Bad Request',
        'status': 400,
        'detail': 'Request body does not match Booking',
        'errors': [
          {'field': 'id', 'rule': 'min', 'message': 'must be at least 1'},
        ],
      });
    });

    test('do not hide a body that cannot be read at all', () async {
      final (status, body) = await sendJson('PUT', '/bookings/0', '[]');
      expect(status, 400);
      expect(
        jsonDecode(body)['detail'],
        'Request body must be a JSON object',
      );
    });
  });

  group('a JSON body', () {
    test('answers 400 naming the body type when a field has the wrong type',
        () async {
      final (status, body) = await sendJson('POST', '/tickets', '{"id":"x"}');
      expect(status, 400);
      expect(jsonDecode(body), {
        'type': 'about:blank',
        'title': 'Bad Request',
        'status': 400,
        'detail': 'Request body does not match Ticket',
      });
    });

    test('decodes when the field types match', () async {
      final (status, body) = await probe.send(
        'POST',
        '/tickets',
        headers: {'content-type': 'application/json'},
        body: utf8.encode('{"id":3}'),
      );
      expect(status, 200);
      expect(jsonDecode(body), {'id': 3});
    });
  });

  test('a decoder that returns null without a reason answers 500', () async {
    final broken = RatelServer(
      port: 0,
      logToConsole: false,
      registry: RatelRegistry.fromManifest(
        RatelManifest(
          controllers: const [StrictInputControllerDefinition.value],
          jsonCodecs: [
            JsonCodecDefinition<Seat>(
              encode: SeatCodec.definition.encode,
              decode: (fields) => null,
            ),
          ],
        ),
      ),
    );
    await broken.startServer();
    addTearDown(() => broken.stop(force: true));
    final errors = <Object?>[];
    final subscription =
        Logger.root.onRecord.listen((record) => errors.add(record.error));
    addTearDown(subscription.cancel);
    final (status, _) =
        await HttpProbe(broken.boundPort!).send('POST', '/seats');
    expect(status, 500);
    expect(
      errors.whereType<StateError>().single.message,
      contains('The JSON decoder of Seat returned null'),
    );
  });

  group('a body decoded field by field', () {
    test('answers 400 naming every field a decoder rejects', () async {
      expectRejected(
        await sendJson('POST', '/seats', '{"row":"x"}'),
        [
          ('row', 'type', 'must be an integer'),
          ('label', 'required', 'is required'),
        ],
      );
    });

    test('answers 400 naming every missing field of an empty body', () async {
      expectRejected(
        await probe.send('POST', '/seats'),
        [
          ('row', 'required', 'is required'),
          ('label', 'required', 'is required'),
        ],
      );
    });

    test('decodes a form-urlencoded body into typed fields', () async {
      final (status, body) = await probe.send(
        'POST',
        '/seats',
        headers: {'content-type': 'application/x-www-form-urlencoded'},
        body: utf8.encode('row=3&label=A'),
      );
      expect(status, 200);
      expect(jsonDecode(body), {'row': 3, 'label': 'A'});
    });

    test('decodes a multipart body when the route takes only the DTO',
        () async {
      const boundary = 'RATEL';
      final (status, body) = await probe.send(
        'POST',
        '/seats',
        headers: {'content-type': 'multipart/form-data; boundary=$boundary'},
        body: utf8.encode([
          '--$boundary',
          'Content-Disposition: form-data; name="row"',
          '',
          '3',
          '--$boundary',
          'Content-Disposition: form-data; name="label"',
          '',
          'A',
          '--$boundary--',
          '',
        ].join('\r\n')),
      );
      expect(status, 200);
      expect(jsonDecode(body), {'row': 3, 'label': 'A'});
    });
  });
}
