import 'constraint.dart';

final class Email extends Constraint<String> {
  const Email({super.message});

  static const _maxLength = 254;
  static const _maxLocalLength = 64;
  static const _maxLabelLength = 63;

  static final _local = RegExp(r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+$");
  static final _label = RegExp(r'^[a-zA-Z0-9-]+$');

  @override
  String get rule => 'email';

  @override
  String get defaultMessage => 'must be a valid email address';

  @override
  bool isValid(String value) {
    if (value.length > _maxLength) return false;
    final at = value.lastIndexOf('@');
    if (at < 1 || at > _maxLocalLength) return false;
    return _local.hasMatch(value.substring(0, at)) &&
        value.substring(at + 1).split('.').every(_isLabel);
  }

  static bool _isLabel(String label) =>
      label.length <= _maxLabelLength &&
      _label.hasMatch(label) &&
      !label.startsWith('-') &&
      !label.endsWith('-');
}
