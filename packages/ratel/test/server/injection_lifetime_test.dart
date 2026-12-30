import 'dart:async';

import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

import '../support/fixtures/injection/disk_bindings.dart';
import '../support/fixtures/injection/disk_storage.dart';
import '../support/fixtures/injection/fake_note_repository.dart';
import '../support/fixtures/injection/memory_bindings.dart';
import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/note_repository.dart';
import '../support/fixtures/injection/note_service.dart';
import '../support/fixtures/injection/notes_bindings.dart';
import '../support/fixtures/injection/notes_manifest.dart';
import '../support/fixtures/injection/storage.dart';
import '../support/http_probe.dart';

void main() {
  setUp(() {
    final previous = Injector.ambient;
    Injector.ambient = Injector.scoped();
    addTearDown(() => Injector.ambient = previous);
  });

  RatelServer create(
    Bindings? bindings, {
    RatelRegistry? registry,
    List<Middleware> middlewares = const [],
    Future<void> Function()? onStartup,
    Future<void> Function()? onShutdown,
  }) {
    final server = RatelServer(
      port: 0,
      bindings: bindings,
      registry: registry ?? RatelRegistry.fromManifest(NotesManifest.value),
      middlewares: middlewares,
      onStartup: onStartup,
      onShutdown: onShutdown,
    );
    addTearDown(() => server.stop(force: true));
    return server;
  }

  Future<RatelServer> serve([Bindings? bindings]) async {
    final server = create(bindings);
    await server.startServer();
    return server;
  }

  Future<String> get(RatelServer server, String path) async {
    final (status, body) = await HttpProbe(server.boundPort!).send('GET', path);
    expect(status, 200, reason: body);
    return body;
  }

  NotesBindings storage(String name) => NotesBindings(MemoryStorage(name));

  test('a second server uses the registrations of its own bindings', () async {
    final first = await serve(storage('A'));
    expect(await get(first, '/notes/source'), 'A');
    await first.stop();

    final second = await serve(storage('B'));

    expect(await get(second, '/notes/source'), 'B');
    expect(Injector().get<NoteRepository>().source, 'B');
  });

  test('a new ambient injector starts empty', () async {
    final first = await serve(storage('A'));
    expect(await get(first, '/notes/source'), 'A');

    Injector.ambient = Injector.scoped();
    final second = await serve(storage('B'));

    expect(await get(second, '/notes/source'), 'B');
    expect(await get(first, '/notes/source'), 'A');
  });

  test('controllers and Injector().get share one instance', () async {
    final server = await serve(storage('A'));

    final id = await get(server, '/notes/service');

    expect(await get(server, '/notes/service'), id);
    expect(await get(server, '/archive/service'), id);
    expect('${identityHashCode(Injector().get<NoteService>())}', id);
  });

  test('provided instances end with the server, registered ones stay',
      () async {
    final injector = Injector()..put<Storage>(() => MemoryStorage('kept'));
    final kept = injector.get<Storage>();
    final first = await serve();
    await get(first, '/notes/source');
    final before = injector.get<NoteService>();
    await first.stop();

    final second = await serve();

    expect(await get(second, '/notes/source'), 'kept');
    expect(injector.get<Storage>(), same(kept));
    expect(injector.get<NoteService>(), isNot(same(before)));
  });

  test('a registered instance built from a provided one ends with it',
      () async {
    final injector = Injector()
      ..put<Storage>(() => MemoryStorage('kept'))
      ..put(() => NoteService(Injector().get()));
    final first = await serve();
    final before = injector.get<NoteService>();
    await first.stop();

    await serve();

    final after = injector.get<NoteService>();
    expect(after, isNot(same(before)));
    expect(after.notes, same(injector.get<NoteRepository>()));
  });

  test('a registered instance built from registered ones survives the server',
      () async {
    final server = await serve(storage('A'));
    final injector = Injector()..get<NoteRepository>();
    injector
      ..put<NoteRepository>(FakeNoteRepository.new)
      ..put(() => NoteService(Injector().get()));
    final before = injector.get<NoteService>();

    await server.stop();

    expect(injector.get<NoteService>(), same(before));
  });

  test('onShutdown still sees the instances the server used', () async {
    late NoteService closing;
    final server = create(
      storage('A'),
      onShutdown: () async => closing = Injector().get<NoteService>(),
    );
    await server.startServer();
    final used = Injector().get<NoteService>();

    await server.stop();

    expect(closing, same(used));
    expect(Injector().contains<Storage>(), isFalse);
  });

  test('instances live until the last server that shares them stops', () async {
    Injector().put<Storage>(() => MemoryStorage('shared'));
    final first = await serve();
    final second = await serve();
    final id = await get(first, '/notes/service');
    expect(await get(second, '/notes/service'), id);
    await first.stop();

    expect(await get(second, '/notes/service'), id);
  });

  test('a factory shared by servers runs once for each different dependency',
      () async {
    var built = 0;
    Injector().put(() {
      built++;
      return NoteService(Injector().get());
    });
    final first = await serve(storage('A'));
    final second = await serve(storage('B'));

    expect(await get(first, '/notes/source'), 'A');
    expect(await get(second, '/notes/source'), 'B');
    expect(await get(first, '/archive/service'), isNotEmpty);
    expect(built, 2);
  });

  test('a factory that asked contains keeps its instance', () async {
    final injector = Injector()
      ..put<Storage>(() => DiskStorage('unused'))
      ..put(FakeNoteRepository.new)
      ..put(() {
        Injector().contains<Storage>();
        return NoteService(Injector().get<FakeNoteRepository>());
      });
    final before = injector.get<NoteService>();

    for (var run = 0; run < 3; run++) {
      final server = await serve();
      await server.stop();
      expect(injector.get<NoteService>(), same(before), reason: 'run $run');
    }
  });

  test('a fake registered over the bindings replaces a dependency', () async {
    final server = create(storage('A'));
    Injector().put<NoteRepository>(FakeNoteRepository.new);
    await server.startServer();

    expect(await get(server, '/notes/source'), 'fake');
  });

  group('bindings end with their server', () {
    for (final (description, before) in [
      ('the type itself', NotesBindings(MemoryStorage('A'))),
      ('another subtype', MemoryBindings('A')),
    ]) {
      test('when the server before it registered $description', () async {
        final first = await serve(before);
        expect(await get(first, '/notes/source'), 'A');
        await first.stop();

        final second = await serve(DiskBindings('B'));

        expect(await get(second, '/notes/source'), 'B');
      });
    }

    test('and leave what was registered directly', () async {
      final kept = MemoryStorage('kept');
      Injector().put<Storage>(() => kept);
      final server = await serve(storage('A'));
      expect(await get(server, '/notes/source'), 'A');

      await server.stop();

      expect(Injector().get<Storage>(), same(kept));
    });

    test('and never replace those of another server', () async {
      final older = await serve(storage('A'));
      final id = await get(older, '/notes/service');
      final newer = await serve(DiskBindings('B'));
      expect(await get(older, '/notes/service'), id);
      expect(await get(newer, '/notes/source'), 'B');

      await newer.stop();

      expect(await get(older, '/notes/service'), id);
      expect(await get(older, '/notes/source'), 'A');
    });

    test('and come back with it, under a fake registered later', () async {
      final server = create(storage('A'));
      Injector().put<NoteRepository>(FakeNoteRepository.new);
      await server.startServer();
      await server.stop();
      expect(Injector().contains<Storage>(), isFalse);

      await server.startServer();

      expect(Injector().get<Storage>().name, 'A');
      expect(await get(server, '/notes/source'), 'fake');
    });

    test('also when it fails to start', () async {
      var attempts = 0;
      final server = create(
        MemoryBindings('A'),
        onStartup: () async {
          if (attempts++ == 0) throw StateError('cannot connect');
        },
      );
      await expectLater(server.startServer(), throwsStateError);

      final other = await serve(DiskBindings('B'));
      expect(await get(other, '/notes/source'), 'B');
      await other.stop();
      await server.startServer();
      expect(await get(server, '/notes/source'), 'A');
    });

    test('and follow it to the injector it starts with', () async {
      final server = create(storage('A'));
      final left = Injector.ambient;
      Injector.ambient = Injector.scoped();

      await server.startServer();

      expect(await get(server, '/notes/source'), 'A');
      expect(left.contains<Storage>(), isFalse);
    });
  });

  test('a request still running when the server stops keeps its instances',
      () async {
    final entered = Completer<void>();
    final gate = Completer<void>();
    final built = <NoteService>[];
    final first = create(
      storage('A'),
      middlewares: [
        (ctx, next) async {
          entered.complete();
          await gate.future;
          return next();
        },
      ],
      onShutdown: () async => built.add(Injector().get()),
    );
    await first.startServer();
    final pending = HttpProbe(first.boundPort!).send('GET', '/notes/service');
    await entered.future;
    await first.stop();

    final second = await serve(storage('B'));
    gate.complete();

    expect(await pending, (200, '${identityHashCode(built.single)}'));
    expect(await get(second, '/notes/source'), 'B');
    expect(Injector().get<NoteService>(), isNot(same(built.single)));
  });

  test('constructing a server changes nothing for one that runs', () async {
    final registry = RatelRegistry.fromManifest(NotesManifest.value);
    final running = create(storage('A'), registry: registry);
    await running.startServer();
    final service = Injector().get<NoteService>();

    create(null, registry: RatelRegistry());
    expect(Injector().get<NoteService>(), same(service));

    Injector.ambient = Injector.scoped();
    final idle = create(storage('B'), registry: registry);
    expect(await get(running, '/notes/source'), 'A');
    await running.stop();

    await idle.startServer();
    expect(await get(idle, '/notes/source'), 'B');
  });

  test('what onStartup builds survives another server that stops', () async {
    final first = await serve(storage('A'));
    late NoteService warm;
    final second = create(
      null,
      onStartup: () async {
        Injector().put<Storage>(() => DiskStorage('warm'));
        warm = Injector().get();
        await first.stop();
      },
    );

    await second.startServer();

    expect(await get(second, '/notes/service'), '${identityHashCode(warm)}');
  });

  test('stop discards what a server that never started built', () async {
    Injector().put<Storage>(() => MemoryStorage('kept'));
    final server = create(null);
    final before = Injector().get<NoteService>();

    await server.stop();

    create(null);
    expect(Injector().get<NoteService>(), isNot(same(before)));
  });
}
