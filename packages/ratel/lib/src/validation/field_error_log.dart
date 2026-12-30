import 'field_error.dart';

final class FieldErrorLog {
  static const maxErrors = 1000;

  static const maxUnwoundLevels = 50000;

  final List<FieldError> errors = [];
  String? refusal;
  int _unwoundLevels = 0;

  bool get isFull =>
      errors.length >= maxErrors || _unwoundLevels >= maxUnwoundLevels;

  void unwound(int levels) => _unwoundLevels += levels;
}
