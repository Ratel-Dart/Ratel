import 'articles_schema.dart';
import 'users_schema.dart';

abstract final class AppSchema {
  static const migrations = [
    ...UsersSchema.migrations,
    ...ArticlesSchema.migrations,
  ];
}
