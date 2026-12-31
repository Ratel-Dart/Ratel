import 'package:ratel/ratel.dart';
import 'package:ratel/src/dependency_injector/server_injection.dart';
import 'package:test/test.dart';

import '../support/fixtures/injection/fake_note_repository.dart';
import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/note_archive.dart';
import '../support/fixtures/injection/note_page.dart';
import '../support/fixtures/injection/note_repository.dart';
import '../support/fixtures/injection/note_service.dart';
import '../support/fixtures/injection/notes_controller.dart';
import '../support/fixtures/injection/notes_manifest.dart';
import '../support/fixtures/injection/page_manifest.dart';
import '../support/fixtures/injection/retry_policy.dart';
import '../support/fixtures/injection/storage.dart';

void main() {
  late Injector injector;

  setUp(() {
    final previous = Injector.ambient;
    injector = Injector.ambient = Injector.scoped();
    addTearDown(() => Injector.ambient = previous);
    ServerInjection.of(injector, NotesManifest.value);
    injector.put(() => MemoryStorage('memory'));
  });

  test('get builds a class of the project once', () {
    final service = injector.get<NoteService>();

    expect(service.notes.source, 'memory');
    expect(injector.get<NoteService>(), same(service));
    expect(injector.get<NoteRepository>(), same(service.notes));
    expect(injector.get<NotesController>().service, same(service));
  });

  test('contains answers only for what is registered', () {
    expect(injector.contains<NoteService>(), isFalse);
    injector.get<NoteService>();
    expect(injector.contains<NoteService>(), isFalse);

    injector.put(() => NoteService(FakeNoteRepository()));

    expect(injector.contains<NoteService>(), isTrue);
  });

  test('a hand-written factory can ask for a provided class', () {
    injector
        .put(() => NoteService(injector.get(), retry: const RetryPolicy(1)));

    final controller = injector.get<NotesController>();

    expect(controller.service.retry.attempts, 1);
    expect(controller.service.notes, same(injector.get<NoteRepository>()));
  });

  test('a registration beats the class Ratel would provide', () {
    injector.put<NoteRepository>(FakeNoteRepository.new);
    expect(injector.get<NotesController>().service.notes.source, 'fake');
  });

  test('a registered subtype beats the class Ratel would provide', () {
    injector.put(FakeNoteRepository.new);
    expect(injector.get<NotesController>().service.notes.source, 'fake');
  });

  test('a default value gives way to a registration of its type', () {
    injector.put(() => const RetryPolicy(9));

    expect(injector.get<NoteService>().retry.attempts, 9);
  });

  test('a nullable parameter takes a registration that may be null', () {
    final repository = FakeNoteRepository();
    injector
      ..put(() => NoteArchive(NoteService(repository)))
      ..put<RetryPolicy?>(() => null);

    final service = injector.get<NoteService>();
    expect(service.archive?.notes.notes, same(repository));
    expect(service.retry.attempts, 5);
  });

  test('a nullable parameter goes without a class registered as null', () {
    injector.put<NoteArchive?>(() => null);
    expect(injector.get<NoteService>().archive, isNull);
  });

  group('an optional parameter', () {
    setUp(() => ServerInjection.of(injector, PageManifest.value));

    test('stays null instead of getting a class nobody registered', () {
      expect(injector.get<NotePage>().notes, isNull);
    });

    test('takes what is registered', () {
      final notes = FakeNoteRepository();
      injector.put<NoteRepository>(() => notes);
      expect(injector.get<NotePage>().notes, same(notes));
    });

    test('never takes a registered plain value', () {
      injector.put(() => 'postgres://admin:secret@db/app');

      final page = injector.get<NotePage>();

      expect(page.title, 'Notes');
      expect(page.footer, isNull);
    });
  });

  test('a nullable parameter that leads back to its owner is null', () {
    final archive = injector.get<NoteArchive>();
    expect(archive.notes.archive, isNull);
    expect(injector.get<NoteService>(), same(archive.notes));
  });

  test('replacing a registration leaves what was built from it', () {
    final before = injector.get<NotesController>();

    injector.put(() => MemoryStorage('second'));

    expect(injector.get<Storage>().name, 'second');
    expect(injector.get<NotesController>(), same(before));
  });

  test('clear forgets the provided instances', () {
    final before = injector.get<NoteService>();
    injector
      ..clear()
      ..put(() => MemoryStorage('again'));

    final after = injector.get<NoteService>();

    expect(after, isNot(same(before)));
    expect(after.notes.source, 'again');
  });
}
