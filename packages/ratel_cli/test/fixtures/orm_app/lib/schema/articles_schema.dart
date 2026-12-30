import 'package:ratel_orm/ratel_orm.dart';

abstract final class ArticlesSchema {
  static const migrations = [
    Migration(
      id: '002_create_articles',
      up: [
        'CREATE TABLE articles ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'title TEXT NOT NULL, '
            'author_id INTEGER NOT NULL REFERENCES users (id) '
            'ON DELETE CASCADE)',
      ],
    ),
  ];
}
