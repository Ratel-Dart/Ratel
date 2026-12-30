import 'note_repository.dart';

class NotePage {
  NotePage({this.title = 'Notes', this.footer, this.notes});

  final String title;
  final String? footer;
  final NoteRepository? notes;
}
