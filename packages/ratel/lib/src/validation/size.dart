import 'constraint.dart';

final class Size extends Constraint<Object> {
  const Size({this.min = 0, this.max, super.message});

  final int min;
  final int? max;

  @override
  String get rule => 'size';

  @override
  String get defaultMessage => switch (max) {
        null => 'size must be at least $min',
        final max when min == 0 => 'size must be at most $max',
        final max => 'size must be between $min and $max',
      };

  @override
  bool isValid(Object value) {
    final size = _sizeOf(value);
    final limit = max;
    return size >= min && (limit == null || size <= limit);
  }

  static int _sizeOf(Object value) => switch (value) {
        String(:final length) => length,
        Iterable(:final length) => length,
        Map(:final length) => length,
        _ => throw ArgumentError.value(
            value,
            'value',
            'has no size: @Size checks a String, an Iterable or a Map',
          ),
      };
}
