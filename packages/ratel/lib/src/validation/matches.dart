import 'constraint.dart';

final class Matches extends Constraint<String> {
  const Matches(this.pattern, {super.message});

  final String pattern;

  static final Map<String, RegExp> _compiled = {};

  @override
  String get rule => 'matches';

  @override
  String get defaultMessage => 'must match $pattern';

  @override
  bool isValid(String value) => _compiled
      .putIfAbsent(pattern, () => RegExp('^(?:$pattern)\$', unicode: true))
      .hasMatch(value);
}
