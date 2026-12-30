abstract class Constraint<T extends Object> {
  const Constraint({this.message});

  final String? message;

  String get rule;

  String get defaultMessage;

  bool isValid(T value);
}
