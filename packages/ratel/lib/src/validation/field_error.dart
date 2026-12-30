final class FieldError {
  const FieldError({
    required this.field,
    required this.rule,
    required this.message,
  });

  final String field;
  final String rule;
  final String message;

  Map<String, Object?> toJson() =>
      {'field': field, 'rule': rule, 'message': message};

  @override
  bool operator ==(Object other) =>
      other is FieldError &&
      other.field == field &&
      other.rule == rule &&
      other.message == message;

  @override
  int get hashCode => Object.hash(field, rule, message);

  @override
  String toString() => field.isEmpty ? message : '$field $message';
}
