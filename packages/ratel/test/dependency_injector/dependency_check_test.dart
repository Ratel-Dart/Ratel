import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/injection/archive_controller.dart';
import '../support/fixtures/injection/broken_manifest.dart';
import '../support/fixtures/injection/disk_storage.dart';
import '../support/fixtures/injection/fake_note_repository.dart';
import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/note_archive.dart';
import '../support/fixtures/injection/note_repository.dart';
import '../support/fixtures/injection/notes_manifest.dart';
import '../support/fixtures/injection/page_manifest.dart';
import '../support/fixtures/injection/retry_policy.dart';
import '../support/fixtures/injection/storage.dart';
import '../support/fixtures/injection/values_manifest.dart';

void main() {
  late Injector injector;

  setUp(() {
    final previous = Injector.ambient;
    injector = Injector.ambient = Injector.scoped();
    addTearDown(() => Injector.ambient = previous);
  });

  Future<List<String>> problems(RatelManifest manifest) async {
    final server = RatelServer(
      port: 0,
      registry: RatelRegistry.fromManifest(manifest),
    );
    addTearDown(() => server.stop(force: true));
    try {
      await server.startServer();
    } on StateError catch (error) {
      expect(server.boundPort, isNull);
      return error.message.split('\n');
    }
    return const [];
  }

  test('reports every problem of the graph at once', () async {
    expect(await problems(BrokenManifest.value), [
      'NotesController -> NoteService -> NoteRepository needs Storage, which '
          'is not registered. Register it in Bindings.dependencies() with '
          'Injector().put<Storage>(() => ...). Also needed by '
          'ArchiveController.',
      'NotesController -> NoteService needs RetryPolicy, which is not registered. '
          'Ratel cannot build it because it is private. Register it in '
          'Bindings.dependencies() with Injector().put<RetryPolicy>(() => ...).',
      'DateTime is not registered. Register it in Bindings.dependencies() '
          'with Injector().put<DateTime>(() => ...).',
      'ArchiveController -> NoteArchive -> ArchiveController is a loop: none '
          'of them can be built before the others. Make one of the '
          'constructor parameters nullable, or call Injector().get() when the '
          'value is used instead of while it is built.',
    ]);
  });

  test('accepts the graph once the registrations are there', () async {
    injector
      ..put<Storage>(() => MemoryStorage('memory'))
      ..put(() => const RetryPolicy(1))
      ..put<NoteArchive>(() => throw UnimplementedError())
      ..put(() => DateTime(2026));

    expect(await problems(BrokenManifest.value), isEmpty);
  });

  test('does not look below a class that is registered', () async {
    injector
      ..put<NoteRepository>(FakeNoteRepository.new)
      ..put<ArchiveController>(() => throw UnimplementedError());

    expect(await problems(NotesManifest.value), isEmpty);
  });

  for (final (order, controllers) in [
    (
      'before',
      const <ControllerDefinition<Object>>[
        ControllerDefinition<NoteArchive>(),
        ControllerDefinition<ArchiveController>(),
      ]
    ),
    (
      'after',
      const <ControllerDefinition<Object>>[
        ControllerDefinition<ArchiveController>(),
        ControllerDefinition<NoteArchive>(),
      ]
    ),
  ]) {
    test('reports a controller it cannot build $order one that needs it',
        () async {
      final manifest = RatelManifest(
        controllers: controllers,
        providers: [
          const ProviderDefinition<NoteArchive>.unavailable('it is generic'),
          ProviderDefinition<ArchiveController>(
            create: (_) => throw UnimplementedError(),
            dependencies: const [DependencyDefinition<NoteArchive>()],
          ),
        ],
      );
      expect(await problems(manifest), [
        'ArchiveController needs NoteArchive, which is not registered. Ratel '
            'cannot build it because it is generic. Register it in '
            'Bindings.dependencies() with Injector().put<NoteArchive>(() => '
            '...).',
      ]);
    });
  }

  test('asks for nothing an optional parameter goes without', () async {
    expect(await problems(PageManifest.value), isEmpty);
  });

  test('asks for the class around a plain value, not for the value', () async {
    expect(await problems(ValuesManifest.value), [
      'NotesController -> NoteService -> RetryPolicy needs int, which is not '
          'registered. Register RetryPolicy itself in Bindings.dependencies() '
          'with Injector().put<RetryPolicy>(() => RetryPolicy(...)).',
      'NotesController -> NoteService -> NoteRepository needs int, which is '
          'not registered. Register NoteRepository itself in '
          'Bindings.dependencies() with '
          'Injector().put<NoteRepository>(() => NoteRepository(...)).',
      'NotesController -> NoteService needs () => String?, which is not '
          'registered. Register it in Bindings.dependencies() with '
          'Injector().put and that function type as its type argument.',
    ]);

    injector
      ..put<RetryPolicy?>(() => null)
      ..put<NoteRepository>(FakeNoteRepository.new)
      ..put<String? Function()>(() => () => null);
    expect(await problems(ValuesManifest.value), isEmpty);
  });

  test('refuses a registration that may be null where null cannot go',
      () async {
    injector
      ..put<MemoryStorage?>(() => MemoryStorage('memory'))
      ..put<ArchiveController?>(() => null);

    expect(await problems(NotesManifest.value), [
      'NotesController -> NoteService -> NoteRepository needs Storage, which '
          'is registered with a factory that may return null, because its type '
          'is MemoryStorage?. Register one that never does in '
          'Bindings.dependencies() with Injector().put<Storage>(() => ...).',
      'ArchiveController is registered with a factory that may return null, '
          'because its type is ArchiveController?. Register one that never '
          'does in Bindings.dependencies() with '
          'Injector().put<ArchiveController>(() => ...).',
    ]);
  });

  test('builds nothing', () async {
    var built = 0;
    injector.put<Storage>(() {
      built++;
      return MemoryStorage('memory');
    });

    expect(await problems(NotesManifest.value), isEmpty);
    expect(built, 0);
  });

  test('lists the registered types it cannot choose from', () async {
    injector
      ..put(() => MemoryStorage('memory'))
      ..put(() => DiskStorage('disk'));

    expect(await problems(NotesManifest.value), [
      'NotesController -> NoteService -> NoteRepository needs Storage, which '
          'is not registered, and several registered types fit it: '
          'MemoryStorage, DiskStorage. Choose one in Bindings.dependencies() '
          'with Injector().put<Storage>(() => ...).',
    ]);
  });
}
