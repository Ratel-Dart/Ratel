import 'note_repository.dart';
import 'storage.dart';

final class FakeNoteRepository implements NoteRepository {
  @override
  Storage get storage => throw UnimplementedError();

  @override
  String get source => 'fake';
}
