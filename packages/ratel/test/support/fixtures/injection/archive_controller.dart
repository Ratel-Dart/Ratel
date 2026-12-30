import 'note_archive.dart';

class ArchiveController {
  ArchiveController(this.archive);

  final NoteArchive archive;

  Future<int> serviceId() async => identityHashCode(archive.notes);
}
