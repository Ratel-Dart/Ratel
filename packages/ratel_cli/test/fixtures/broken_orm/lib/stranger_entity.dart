import 'package:ratel_orm/ratel_orm.dart';

import 'plain_record.dart';

@Entity()
final class StrangerEntity {
  const StrangerEntity({required this.id, this.record});

  @Id()
  final int id;
  @ManyToOne()
  final PlainRecord? record;
}
