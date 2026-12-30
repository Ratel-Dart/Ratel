import '../exceptions/validation_exception.dart';
import '../validation/field_report.dart';
import 'json_fields.dart';
import 'json_mismatch.dart';
import 'json_reader.dart';

abstract final class JsonValues {
  static const _minInt = -9223372036854775808.0;
  static const _maxIntExclusive = 9223372036854775808.0;
  static const _maxNames = 20;

  static Object? any(Object? json, FieldReport report) => json;

  static String? string(Object? json, FieldReport report) => switch (json) {
        null => null,
        String() => json,
        _ => report.mistyped('a string'),
      };

  static int? integer(Object? json, FieldReport report) => _scalar(
        json,
        report,
        'an integer',
        (given) => switch (given) {
          int() => given,
          double() => _whole(given),
          String() =>
            int.tryParse(given, radix: 10) ?? _whole(double.tryParse(given)),
          _ => null,
        },
      );

  static double? real(Object? json, FieldReport report) => _scalar(
        json,
        report,
        'a number',
        (given) => switch (given) {
          num() => given.toDouble(),
          String() => _finite(double.tryParse(given)),
          _ => null,
        },
      );

  static num? number(Object? json, FieldReport report) => _scalar(
        json,
        report,
        'a number',
        (given) => switch (given) {
          num() => given,
          String() =>
            int.tryParse(given, radix: 10) ?? _finite(double.tryParse(given)),
          _ => null,
        },
      );

  static bool? boolean(Object? json, FieldReport report) => _scalar(
        json,
        report,
        'a boolean',
        (given) => switch (given) {
          bool() => given,
          String() => switch (given.trim().toLowerCase()) {
              'true' || 'on' => true,
              'false' => false,
              _ => null,
            },
          _ => null,
        },
      );

  static DateTime? dateTime(Object? json, FieldReport report) => _scalar(
        json,
        report,
        'an ISO-8601 date-time string',
        (given) => given is String ? DateTime.tryParse(given.trim()) : null,
      );

  static Uri? uri(Object? json, FieldReport report) => switch (json) {
        null => null,
        String() => Uri.tryParse(json) ?? report.mistyped('a URI string'),
        _ => report.mistyped('a URI string'),
      };

  static BigInt? bigInt(Object? json, FieldReport report) => _scalar(
        json,
        report,
        'an integer',
        (given) => switch (given) {
          int() => BigInt.from(given),
          String() => BigInt.tryParse(given, radix: 10),
          _ => null,
        },
      );

  static JsonReader<E> enumeration<E extends Enum>(List<E> values) =>
      (json, report) {
        if (json == null || _isBlank(json)) return null;
        for (final candidate in values) {
          if (candidate.name == json) return candidate;
        }
        return report.mistyped('one of ${_names(values)}');
      };

  static JsonReader<T> object<T extends Object>(
    T? Function(JsonFields fields) decode,
  ) =>
      (json, report) {
        final object = _object(json, report);
        if (object == null || report.isFull) return null;
        try {
          return decode(JsonFields(object, report));
        } on ValidationException catch (failure) {
          if (failure.errors.isEmpty) rethrow;
          return report.include(failure);
        } catch (error) {
          if (!JsonMismatch.isCausedBy(error)) rethrow;
          return report.refused(T);
        }
      };

  static JsonReader<List<T>> list<T extends Object>(JsonReader<T> item) =>
      (json, report) => _list<T>(json, report, _present(item));

  static JsonReader<List<T?>> listOfNullable<T extends Object>(
    JsonReader<T> item,
  ) =>
      (json, report) => _list<T?>(json, report, item);

  static JsonReader<Set<T>> set<T extends Object>(JsonReader<T> item) =>
      (json, report) => _list<T>(json, report, _present(item))?.toSet();

  static JsonReader<Set<T?>> setOfNullable<T extends Object>(
    JsonReader<T> item,
  ) =>
      (json, report) => _list<T?>(json, report, item)?.toSet();

  static JsonReader<Map<String, T>> map<T extends Object>(
    JsonReader<T> value,
  ) =>
      (json, report) => _map<T>(json, report, _present(value));

  static JsonReader<Map<String, T?>> mapOfNullable<T extends Object>(
    JsonReader<T> value,
  ) =>
      (json, report) => _map<T?>(json, report, value);

  static T? _scalar<T extends Object>(
    Object? json,
    FieldReport report,
    String expected,
    T? Function(Object given) parse,
  ) {
    if (json == null || _isBlank(json)) return null;
    return parse(json) ?? report.mistyped(expected);
  }

  static bool _isBlank(Object json) => json is String && json.trim().isEmpty;

  static String _names(List<Enum> values) {
    final shown = values.take(_maxNames).map((value) => value.name).join(', ');
    final hidden = values.length - _maxNames;
    return hidden > 0 ? '$shown and $hidden more' : shown;
  }

  static JsonReader<T> _present<T extends Object>(JsonReader<T> read) =>
      (json, report) {
        final start = report.mark;
        final value = read(json, report);
        if (value == null && !report.failedSince(start)) report.missing();
        return value;
      };

  static Map<String, Object?>? _object(Object? json, FieldReport report) {
    if (json == null) return null;
    if (report.isTooDeep) return report.tooDeep();
    if (json is Map<String, Object?>) return json;
    if (json is Map && json.keys.every((key) => key is String)) {
      return json.cast<String, Object?>();
    }
    return report.mistyped('a JSON object');
  }

  static List<T>? _list<T>(
    Object? json,
    FieldReport report,
    T? Function(Object? json, FieldReport report) read,
  ) {
    if (json == null) return null;
    if (report.isTooDeep) return report.tooDeep();
    if (json is! List) return report.mistyped('a JSON array');
    final values = <T>[];
    for (final (index, given) in json.indexed) {
      if (report.isFull) break;
      final value = read(given, report.item(index));
      if (value is T) values.add(value);
    }
    return values;
  }

  static Map<String, T>? _map<T>(
    Object? json,
    FieldReport report,
    T? Function(Object? json, FieldReport report) read,
  ) {
    final object = _object(json, report);
    if (object == null) return null;
    final values = <String, T>{};
    for (final MapEntry(:key, value: given) in object.entries) {
      if (report.isFull) break;
      final value = read(given, report.entry(key));
      if (value is T) values[key] = value;
    }
    return values;
  }

  static int? _whole(double? value) {
    if (value == null || value != value.truncateToDouble()) return null;
    if (value < _minInt || value >= _maxIntExclusive) return null;
    return value.toInt();
  }

  static double? _finite(double? value) =>
      value != null && value.isFinite ? value : null;
}
