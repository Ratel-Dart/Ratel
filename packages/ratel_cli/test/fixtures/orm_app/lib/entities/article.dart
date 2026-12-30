import 'package:ratel_orm/ratel_orm.dart';

import 'user.dart';

@Entity(table: 'articles')
final class Article {
  const Article({
    this.id,
    required this.title,
    required this.authorId,
    this.author,
  });

  @Id()
  final int? id;
  final String title;
  final int authorId;
  @ManyToOne()
  final User? author;
}
