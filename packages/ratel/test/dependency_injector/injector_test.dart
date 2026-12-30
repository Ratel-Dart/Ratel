import 'dart:math';

import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

import '../support/fakes/fake_service.dart';
import '../support/fixtures/injection/disk_storage.dart';
import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/nested.dart';
import '../support/fixtures/injection/note_repository.dart';
import '../support/fixtures/injection/storage.dart';

void main() {
  Matcher fails<E extends Object>(Object message) => throwsA(
        isA<E>().having((error) => '$error', 'message', message),
      );

  group('Injector', () {
    test('returns the same singleton instance on repeated get', () {
      final injector = Injector();
      injector.put<FakeService>(FakeService.new);

      final a = injector.get<FakeService>();
      final b = injector.get<FakeService>();

      expect(identical(a, b), isTrue);
    });

    test('put replaces an instance already built by get', () {
      final injector = Injector.scoped();
      final first = FakeService();
      final second = FakeService();
      injector.put<FakeService>(() => first);
      expect(identical(injector.get<FakeService>(), first), isTrue);

      injector.put<FakeService>(() => second);

      expect(identical(injector.get<FakeService>(), second), isTrue);
    });

    test('throws when the requested type is not registered', () {
      expect(
        Injector.scoped().get<FakeService>,
        fails<Exception>(
          'Exception: FakeService is not registered. Register it in '
          'Bindings.dependencies() with '
          'Injector().put<FakeService>(() => ...). Without a registration, '
          'Ratel builds a class of your project only when a constructor it '
          'calls, or an Injector().get call in lib/ or next to the entrypoint, '
          'names that class.',
        ),
      );
    });
  });

  group('lookup by type', () {
    test('uses the only registered subtype', () {
      final storage = MemoryStorage('memory');
      final injector = Injector.scoped()..put(() => storage);

      expect(injector.contains<Storage>(), isTrue);
      expect(injector.get<Storage>(), same(storage));
    });

    test('prefers the exact type', () {
      final injector = Injector.scoped()
        ..put(() => MemoryStorage('memory'))
        ..put<Storage>(() => DiskStorage('disk'))
        ..put(() => DiskStorage('other'));

      expect(injector.get<Storage>().name, 'disk');
    });

    test('refuses to choose between several subtypes and lists them', () {
      final injector = Injector.scoped()
        ..put(() => MemoryStorage('memory'))
        ..put(() => DiskStorage('disk'));

      expect(injector.contains<Storage>(), isFalse);
      expect(
        injector.get<Storage>,
        fails<StateError>(contains(
          'Storage is not registered, and several registered types fit it: '
          'MemoryStorage, DiskStorage. Choose one in Bindings.dependencies() '
          'with Injector().put<Storage>(() => ...).',
        )),
      );
    });

    test('does not hand out an arbitrary registration as an Object', () {
      final injector = Injector.scoped()..put(() => MemoryStorage('memory'));

      expect(injector.contains<Object>(), isFalse);
      expect(injector.get<Object>, throwsA(isA<Exception>()));

      injector.put<Object>(() => 'exact');
      expect(injector.get<Object>(), 'exact');
    });
  });

  group('a nullable type', () {
    test('is looked up like the type itself', () {
      final storage = MemoryStorage('exact');
      final injector = Injector.scoped()
        ..put<Storage>(() => storage)
        ..put(() => DiskStorage('subtype'));

      final Storage? inferred = injector.get();

      expect(inferred, same(storage));
      expect(injector.contains<Storage?>(), isTrue);
    });

    test('is null when nothing is registered', () {
      final injector = Injector.scoped();
      expect(injector.get<Storage?>(), isNull);
      expect(injector.contains<Storage?>(), isFalse);
    });

    test('replaces a registration of the type itself', () {
      final injector = Injector.scoped()
        ..put<Storage>(() => MemoryStorage('first'))
        ..put<Storage?>(() => null);
      expect(injector.get<Storage?>(), isNull);
    });

    test('is refused where null cannot go', () {
      final injector = Injector.scoped()
        ..put<MemoryStorage?>(() => MemoryStorage('memory'));

      expect(injector.get<Storage?>()?.name, 'memory');
      expect(injector.contains<Storage>(), isFalse);
      expect(
        injector.get<Storage>,
        fails<StateError>(contains(
          'Storage is registered with a factory that may return null, because '
          'its type is MemoryStorage?. Register one that never does in '
          'Bindings.dependencies() with Injector().put<Storage>(() => ...).',
        )),
      );
    });

    test('never shows up in advice', () {
      final injector = Injector.scoped()
        ..put(() => MemoryStorage('memory'))
        ..put(() => DiskStorage('disk'));

      expect(
        injector.get<Storage?>,
        fails<StateError>(contains('Injector().put<Storage>(() => ...)')),
      );
    });
  });

  test('put refuses a factory that does not say what it creates', () {
    final injector = Injector.scoped();
    for (final register in [
      () => injector.put(() => throw UnimplementedError()),
      () => injector.put(() => null),
    ]) {
      expect(
        register,
        throwsA(isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('Name the type: Injector().put<MyType>(() => ...).'),
        )),
      );
    }
    expect(injector.contains<Storage>(), isFalse);
  });

  group('factories that use the injector', () {
    late Injector injector;

    setUp(() {
      injector = Injector.scoped()
        ..put<Storage>(() => MemoryStorage('first'))
        ..put(() => NoteRepository(injector.get()));
    });

    test('keep their instance when something they used is replaced', () {
      final before = injector.get<NoteRepository>();

      injector.put<Storage>(() => MemoryStorage('second'));

      expect(injector.get<Storage>().name, 'second');
      expect(injector.get<NoteRepository>(), same(before));
      expect(before.source, 'first');
    });

    test('keep their instance when an unrelated type is registered', () {
      final before = injector.get<NoteRepository>();

      injector
        ..put<FakeService>(FakeService.new)
        ..put(() => DiskStorage('unused'));

      expect(injector.get<NoteRepository>(), same(before));
    });

    test('see the injector that runs them', () {
      injector.put(() => NoteRepository(Injector().get()));
      expect(injector.get<NoteRepository>().source, 'first');
    });

    test('keep their instance when a type they did without is registered', () {
      injector.put(() => DiskStorage('${injector.get<Uri?>()}'));
      expect(injector.get<DiskStorage>().name, 'null');

      injector.put(() => Uri(path: 'late'));

      expect(injector.get<DiskStorage>().name, 'null');
    });

    test('name the chain when they need each other', () {
      injector.put<Storage>(
        () => MemoryStorage(injector.get<NoteRepository>().source),
      );

      expect(
        injector.get<Storage>,
        fails<StateError>(
          contains('Storage -> NoteRepository -> Storage is a loop'),
        ),
      );
    });

    test('can ask whether a type that needs them is registered', () {
      injector.put<Storage>(
        () => MemoryStorage('${injector.contains<NoteRepository>()}'),
      );
      final repository = injector.get<NoteRepository>();
      expect(repository.source, 'true');

      injector.put<FakeService>(FakeService.new);

      expect(injector.get<NoteRepository>(), same(repository));
    });

    test('can go on without a type that needs them', () {
      injector.put<Storage>(() {
        try {
          return MemoryStorage(injector.get<NoteRepository>().source);
        } on StateError {
          return MemoryStorage('alone');
        }
      });
      final storage = injector.get<Storage>();
      expect(storage.name, 'alone');

      injector.put<FakeService>(FakeService.new);

      expect(injector.get<Storage>(), same(storage));
      expect(injector.get<NoteRepository>().source, 'alone');
    });

    test('name the chain when something is missing, and can be retried', () {
      injector.clear();
      injector.put(() => NoteRepository(injector.get()));
      expect(
        injector.get<NoteRepository>,
        fails<Exception>(
          contains('NoteRepository needs Storage, which is not registered.'),
        ),
      );

      injector.put<Storage>(() => MemoryStorage('late'));
      expect(injector.get<NoteRepository>().source, 'late');
    });
  });

  test('put costs the same however many services are built', () {
    void fill<T>(Injector injector, int depth) {
      injector
        ..put(() => Nested<T>())
        ..get<Nested<T>>();
      if (depth > 0) fill<Nested<T>>(injector, depth - 1);
    }

    int fastest(Injector injector) => Iterable.generate(7, (_) {
          final watch = Stopwatch()..start();
          for (var i = 0; i < 1000; i++) {
            injector
              ..put(FakeService.new)
              ..get<FakeService>();
          }
          return watch.elapsedMicroseconds;
        }).reduce(min);

    final full = Injector.scoped();
    fill<int>(full, 100);

    expect(fastest(full), lessThan(10 * fastest(Injector.scoped())));
  });
}
