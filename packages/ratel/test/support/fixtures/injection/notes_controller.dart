import 'note_service.dart';

class NotesController {
  NotesController(this.service);

  final NoteService service;

  Future<String> source() async => service.notes.source;

  Future<int> serviceId() async => identityHashCode(service);
}
