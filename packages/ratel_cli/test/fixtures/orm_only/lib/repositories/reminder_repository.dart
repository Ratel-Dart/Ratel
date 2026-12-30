import 'package:ratel_orm/ratel_orm.dart';

import '../entities/reminder.dart';

final class ReminderRepository extends RatelRepository<Reminder, int> {
  ReminderRepository(super.driver);
}
