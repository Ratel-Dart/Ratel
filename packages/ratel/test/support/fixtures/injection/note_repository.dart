import 'storage.dart';

class NoteRepository {
  NoteRepository(this.storage);

  final Storage storage;

  String get source => storage.name;
}
