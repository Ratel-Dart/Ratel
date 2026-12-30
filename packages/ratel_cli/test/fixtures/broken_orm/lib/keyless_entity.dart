import 'package:ratel_orm/ratel_orm.dart';

import 'account.dart';

@Entity()
final class KeylessEntity {
  const KeylessEntity({required this.id, this.account});

  @Id()
  final int id;
  @ManyToOne()
  final Account? account;
}
