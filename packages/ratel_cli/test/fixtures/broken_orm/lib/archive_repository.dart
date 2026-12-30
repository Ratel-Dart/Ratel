import 'package:ratel_orm/ratel_orm.dart';

import 'account_archive.dart';

final class ArchiveRepository extends RatelRepository<AccountArchive, int> {
  ArchiveRepository(super.driver);

  Future<List<AccountArchive>> owned() => findAll(include: {'owner'});
}
