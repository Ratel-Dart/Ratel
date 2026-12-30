final class Comment {
  Comment(
    this.text, {
    this.parent,
    this.replies = const [],
    this.byAuthor = const {},
  });

  final String text;
  final List<Comment> replies;
  final Map<String, List<Comment>> byAuthor;
  Comment? parent;
}
