import 'constraint.dart';

final class Max extends Constraint<num> {
  const Max(this.value, {super.message});

  final num value;

  @override
  String get rule => 'max';

  @override
  String get defaultMessage => 'must be at most $value';

  @override
  bool isValid(num value) => value <= this.value;
}
