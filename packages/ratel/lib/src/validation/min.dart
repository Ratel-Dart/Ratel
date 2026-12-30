import 'constraint.dart';

final class Min extends Constraint<num> {
  const Min(this.value, {super.message});

  final num value;

  @override
  String get rule => 'min';

  @override
  String get defaultMessage => 'must be at least $value';

  @override
  bool isValid(num value) => value >= this.value;
}
