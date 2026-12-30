import 'package:ratel/ratel.dart';

final class Slug extends Constraint<String> {
  const Slug({this.separators = const ['-'], super.message});

  final List<String> separators;

  static final _word = RegExp(r'^[a-z0-9]+$');

  @override
  String get rule => 'slug';

  @override
  String get defaultMessage =>
      'must be lowercase words joined by ${separators.join(' or ')}';

  @override
  bool isValid(String value) => separators.fold([value],
      (words, separator) => _split(words, separator)).every(_word.hasMatch);

  static List<String> _split(List<String> words, String separator) =>
      [for (final word in words) ...word.split(separator)];
}
