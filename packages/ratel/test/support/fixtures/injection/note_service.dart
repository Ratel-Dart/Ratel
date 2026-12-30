import 'note_archive.dart';
import 'note_repository.dart';
import 'retry_policy.dart';

class NoteService {
  NoteService(this.notes, {this.retry = const RetryPolicy(5), this.archive});

  final NoteRepository notes;
  final RetryPolicy retry;
  final NoteArchive? archive;
}
