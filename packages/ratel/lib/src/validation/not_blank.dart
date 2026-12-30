import 'constraint.dart';

final class NotBlank extends Constraint<String> {
  const NotBlank({super.message});

  @override
  String get rule => 'notBlank';

  @override
  String get defaultMessage => 'must not be blank';

  @override
  bool isValid(String value) => value.trim().isNotEmpty;
}
