import 'comment.dart';

final class Draft {
  Draft({this.pages = '1', Comment? review}) : _review = review;

  final String pages;
  final Comment? _review;
  late String title;
  late final int number;
  late Comment summary;

  String get reviewer => review.text;

  Comment get review => _review!;

  int get pageCount => int.parse(pages);

  int get broken => throw StateError('A bug in the app');
}
