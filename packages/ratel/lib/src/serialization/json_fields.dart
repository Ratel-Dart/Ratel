import '../validation/constraint.dart';
import '../validation/field_report.dart';
import '../validation/inspection.dart';
import '../validation/value_check.dart';
import 'json_reader.dart';
import 'json_sizes.dart';

final class JsonFields {
  JsonFields(this.json, this._report) : _start = _report.mark;

  final Map<String, Object?> json;
  final FieldReport _report;
  final int _start;

  bool get hasErrors => _report.failedSince(_start);

  bool has(String key) => json.containsKey(key);

  T? required<T extends Object>(
    String key,
    JsonReader<T> read, {
    List<Constraint> constraints = const [],
  }) {
    final (:value, :failed) = _read(key, read, constraints);
    if (value == null && !failed) _report.field(key).missing();
    return value;
  }

  T? given<T extends Object>(
    String key,
    JsonReader<T> read, {
    List<Constraint> constraints = const [],
  }) =>
      has(key) ? required(key, read, constraints: constraints) : null;

  T? optional<T extends Object>(
    String key,
    JsonReader<T> read, {
    T? absent,
    List<Constraint> constraints = const [],
  }) {
    if (has(key)) return _read(key, read, constraints).value;
    check(key, absent, constraints);
    return absent;
  }

  T? defaulted<T extends Object>(
    String key,
    JsonReader<T> read,
    T fallback, {
    List<Constraint> constraints = const [],
  }) {
    final (:value, :failed) = _read(key, read, constraints);
    if (value != null || failed) return value;
    check(key, fallback, constraints);
    return fallback;
  }

  void check(String field, Object? value, List<Constraint> constraints) =>
      _report.field(field).check(value, constraints);

  T inspected<T extends Object>(T value, ValueCheck<T> check) {
    Inspection(_report).visit(value, check);
    return value;
  }

  ({T? value, bool failed}) _read<T extends Object>(
    String key,
    JsonReader<T> read,
    List<Constraint> constraints,
  ) {
    final at = _report.field(key);
    final start = at.mark;
    final given = json[key];
    final value = read(given, at);
    if (at.failedSince(start)) {
      JsonSizes.check(given, read, constraints, at);
      return (value: null, failed: true);
    }
    at.check(value, constraints);
    return (value: value, failed: false);
  }
}
