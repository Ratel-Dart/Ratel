import 'package:ratel_orm/ratel_orm.dart';

import '../entities/article.dart';

final class ArticleRepository extends RatelRepository<Article, int> {
  ArticleRepository(super.driver);

  Future<List<Article>> feed() => findAll(include: {'author'});
}
