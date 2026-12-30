import 'package:ratel/ratel.dart';

final class Uppercase extends Constraint<String> {
  const Uppercase({super.message});

  @override
  String get rule => 'uppercase';

  @override
  String get defaultMessage => 'must be in upper case';

  @override
  bool isValid(String value) => value == value.toUpperCase();
}
