import 'package:ratel/ratel.dart';
import 'package:ratel/src/dependency_injector/server_injection.dart';
import 'package:test/test.dart';

import '../support/fixtures/injection/fake_note_repository.dart';
import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/note_archive.dart';
import '../support/fixtures/injection/note_repository.dart';
import '../support/fixtures/injection/note_service.dart';
import '../support/fixtures/injection/notes_controller.dart';
import '../support/fixtures/injection/notes_manifest.dart';
import '../support/fixtures/injection/retry_policy.dart';
import '../support/fixtures/injection/storage.dart';

void main() {
  late Injector injector;

  setUp(() {
    final previous = Injector.ambient;
    injector = Injector.ambient = Injector.scoped();
    addTearDown(() => Injector.ambient = previous);
    ServerInjection.of(NotesManifest.value);
    injector.put(() => MemoryStorage('memory'));
  });

  test('get builds a class of the project once', () {
    final service = injector.get<NoteService>();

    expect(injector.contains<NoteService>(), isTrue);
    expect(service.notes.source, 'memory');
    expect(injector.get<NoteService>(), same(service));
    expect(injector.get<NoteRepository>(), same(service.notes));
    expect(injector.get<NotesController>().service, same(service));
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

  test('a default value stays until its type is registered', () {
    expect(injector.get<NoteService>().retry.attempts, 5);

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

    injector.put<NoteArchive?>(() => null);
    expect(injector.get<NoteService>().archive, isNull);
  });

  test('a nullable parameter that leads back to its owner is null', () {
    final archive = injector.get<NoteArchive>();
    expect(archive.notes.archive, isNull);
    expect(injector.get<NoteService>(), same(archive.notes));
  });

  test('replacing a registration rebuilds only what was built from it', () {
    final before = injector.get<NotesController>();

    injector.put(() => DateTime(2026));
    expect(injector.get<NotesController>(), same(before));

    injector.put<Storage>(() => MemoryStorage('second'));
    final after = injector.get<NotesController>();
    expect(after, isNot(same(before)));
    expect(after.service.notes.source, 'second');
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
