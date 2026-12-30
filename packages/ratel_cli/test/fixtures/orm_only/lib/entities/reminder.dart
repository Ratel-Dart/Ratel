import 'package:ratel_orm/ratel_orm.dart';

import 'note.dart';

@Entity(table: 'reminders')
final class Reminder {
  const Reminder(
      {this.id, required this.noteId, required this.dueAt, this.note});

  @Id()
  final int? id;
  final int noteId;
  final DateTime dueAt;
  @ManyToOne()
  final Note? note;
}
