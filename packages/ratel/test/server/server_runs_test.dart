import 'dart:async';
import 'dart:io';

import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

import '../support/fixtures/injection/connection.dart';
import '../support/fixtures/injection/connection_bindings.dart';
import '../support/fixtures/injection/disk_bindings.dart';
import '../support/fixtures/injection/failing_bindings.dart';
import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/nested_bindings.dart';
import '../support/fixtures/injection/storage.dart';
import '../support/http_probe.dart';

void main() {
  late Injector injector;

  setUp(() {
    final previous = Injector.ambient;
    injector = Injector.ambient = Injector.scoped();
    addTearDown(() => Injector.ambient = previous);
  });

  Future<void> open() => Injector().get<Connection>().open();

  RatelServer create({
    int port = 0,
    Bindings? bindings,
    List<Middleware> middlewares = const [],
    Future<void> Function()? onStartup,
    Future<void> Function()? onShutdown,
    RouteHandler? handler,
  }) {
    final server = RatelServer(
      port: port,
      bindings: bindings ?? ConnectionBindings(),
      middlewares: middlewares,
      onStartup: onStartup ?? open,
      onShutdown: onShutdown,
      registry: RatelRegistry()
        ..register(Route(
          method: 'GET',
          path: '/row',
          handler: handler ??
              (ctx) async => Response.text(
                    data: Injector().get<Connection>().query(),
                  ),
        )),
    );
    addTearDown(() => server.stop(force: true));
    return server;
  }

  Future<(int, String)> row(RatelServer server) =>
      HttpProbe(server.boundPort!).send('GET', '/row');

  group('a request still running when its server stops', () {
    late Completer<void> entered;
    late Completer<void> gate;

    setUp(() {
      entered = Completer();
      gate = Completer();
    });

    Future<void> pause() {
      entered.complete();
      return gate.future;
    }

    for (final (description, use) in [
      ('asks for', () => Injector().get<Connection>()),
      ('asks a kept injector for', () => injector.get<Connection>()),
    ]) {
      test('gets the instance its handler $description', () async {
        final server = create(handler: (ctx) async {
          await pause();
          return Response.text(data: use().query());
        });
        await server.startServer();
        final pending = row(server);
        await entered.future;

        await server.stop();
        gate.complete();

        expect(await pending, (200, 'row'));
        expect(injector.contains<Connection>(), isFalse);
      });
    }

    test('gets the instance its middleware asks for after the handler',
        () async {
      final server = create(middlewares: [
        (ctx, next) async {
          final response = await next();
          await pause();
          return Injector().get<Connection>().isOpen
              ? response
              : Response.text(data: 'closed');
        },
      ]);
      await server.startServer();
      final pending = row(server);
      await entered.future;

      await server.stop();
      gate.complete();

      expect(await pending, (200, 'row'));
    });

    test('is not answered with the instances of the next run', () async {
      final opened = <Connection>[];
      final server = create(
        onStartup: () async {
          opened.add(Injector().get<Connection>());
          await opened.last.open();
        },
        handler: (ctx) async {
          await pause();
          final used = Injector().get<Connection>();
          return Response.text(data: '${opened.indexOf(used)}');
        },
      );
      await server.startServer();
      final pending = row(server);
      await entered.future;

      await server.stop();
      await server.startServer();
      gate.complete();

      expect(await pending, (200, '0'));
      expect(opened.toSet(), hasLength(2));
    });
  });

  test('stop closes what onStartup opened before the start failed', () async {
    final taken = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    addTearDown(taken.close);
    late Connection opened;
    late Connection closed;
    final server = create(
      port: taken.port,
      onStartup: () => (opened = Injector().get()).open(),
      onShutdown: () => (closed = Injector().get()).close(),
    );
    await expectLater(server.startServer(), throwsA(isA<SocketException>()));
    expect(injector.contains<Connection>(), isFalse);

    await server.stop();

    expect(closed, same(opened));
    expect(opened.isOpen, isFalse);
  });

  test('stop runs onShutdown again when a restart failed', () async {
    var shutdowns = 0;
    var starts = 0;
    final server = create(
      onStartup: () async {
        if (starts++ == 1) throw StateError('cannot connect');
      },
      onShutdown: () async => shutdowns++,
    );
    await server.startServer();
    await server.stop();
    await expectLater(server.startServer(), throwsStateError);

    await server.stop();

    expect(shutdowns, 2);
  });

  test('a second start is refused and changes nothing', () async {
    final gate = Completer<void>();
    final server = create(onStartup: () async {
      await gate.future;
      await open();
    });
    final starting = server.startServer();
    await expectLater(server.startServer(), throwsStateError);
    gate.complete();
    await starting;
    await expectLater(server.startServer(), throwsStateError);

    expect(await row(server), (200, 'row'));
    expect(injector.get<Connection>().isOpen, isTrue);
  });

  test('a stop while onStartup runs leaves the server that starts its bindings',
      () async {
    final gate = Completer<void>();
    var shutdowns = 0;
    final server = create(
      onStartup: () async {
        await gate.future;
        Injector().put(() => MemoryStorage('late'));
        await open();
      },
      onShutdown: () async => shutdowns++,
    );
    final starting = server.startServer();
    await server.stop();
    gate.complete();
    await starting;

    expect(await row(server), (200, 'row'));
    expect(injector.get<Connection>().isOpen, isTrue);
    await server.stop();
    expect(shutdowns, 2);
    expect(injector.contains<Connection>(), isFalse);
  });

  test('a restart outlives the stop that was still finishing', () async {
    final gate = Completer<void>();
    var shutdowns = 0;
    final server = create(
      onShutdown: () async {
        final connection = Injector().get<Connection>();
        if (shutdowns++ == 0) await gate.future;
        await connection.close();
      },
    );
    await server.startServer();
    final stopping = server.stop();
    await server.startServer();
    expect(await row(server), (200, 'row'));

    gate.complete();
    await stopping;

    expect(await row(server), (200, 'row'));
    await server.stop();
    expect(shutdowns, 2);
  });

  group('a server is not affected by one with the same bindings', () {
    test('that stops', () async {
      final api = create();
      final admin =
          create(onShutdown: () => Injector().get<Connection>().close());
      await api.startServer();
      await admin.startServer();
      expect(await row(api), (200, 'row'));
      expect(await row(admin), (200, 'row'));

      await admin.stop();

      expect(await row(api), (200, 'row'));
    });

    test('that fails to start', () async {
      final api = create();
      final admin = create(onStartup: () async => throw StateError('no port'));
      await api.startServer();
      await expectLater(admin.startServer(), throwsStateError);

      expect(await row(api), (200, 'row'));
    });

    test('that is created later', () async {
      final api = create();
      await api.startServer();
      final service = injector.get<Connection>();
      create();

      expect(await row(api), (200, 'row'));
      expect(injector.get<Connection>(), isNot(same(service)));
    });
  });

  test('a server without a registration uses the one of another server',
      () async {
    final api = create();
    final admin =
        create(bindings: DiskBindings('admin'), onStartup: () async {});
    await api.startServer();
    await admin.startServer();

    expect(await row(admin), (200, 'row'));
  });

  test('bindings that throw leave the injector as it was', () {
    injector.put<Storage>(() => MemoryStorage('kept'));

    expect(() => create(bindings: FailingBindings()), throwsStateError);

    expect(injector.contains<MemoryStorage>(), isFalse);
    expect(injector.get<Storage>().name, 'kept');
  });

  test('bindings that create a server keep what they register after it',
      () async {
    final bindings = NestedBindings();
    final outer = create(bindings: bindings, onStartup: () async {});
    expect(injector.contains<MemoryStorage>(), isTrue);

    await outer.stop();
    expect(injector.contains<MemoryStorage>(), isFalse);
    expect(injector.get<Storage>().name, 'inner');

    await bindings.inner.stop();
    expect(injector.contains<Storage>(), isFalse);
  });
}
