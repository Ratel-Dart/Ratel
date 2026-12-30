import 'package:ratel/ratel.dart';

final class Capitalized extends Constraint<String> {
  const Capitalized._();

  static const word = Capitalized._();

  @override
  String get rule => 'capitalized';

  @override
  String get defaultMessage => 'must start with a capital letter';

  @override
  bool isValid(String value) =>
      value.isNotEmpty && value[0] == value[0].toUpperCase();
}
