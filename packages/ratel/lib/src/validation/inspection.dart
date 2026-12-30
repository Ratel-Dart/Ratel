import '../serialization/json_mismatch.dart';
import 'constraint.dart';
import 'field_report.dart';
import 'unset_member.dart';
import 'value_check.dart';

final class Inspection {
  Inspection(FieldReport report) : this._(report, Set.identity());

  Inspection._(this._report, this._visited);

  final FieldReport _report;
  final Set<Object> _visited;

  static ValueCheck<Iterable<T?>> items<T extends Object>(
    ValueCheck<T> check,
  ) =>
      (values, inspection) {
        for (final (index, value) in values.indexed) {
          inspection._at(inspection._report.item(index)).visit(value, check);
        }
      };

  static ValueCheck<Map<Object?, T?>> entries<T extends Object>(
    ValueCheck<T> check,
  ) =>
      (values, inspection) {
        for (final MapEntry(:key, :value) in values.entries) {
          inspection._at(inspection._report.entry('$key')).visit(value, check);
        }
      };

  void check<T extends Object>(
    String field,
    T? Function() read,
    List<Constraint> constraints,
  ) {
    final at = _report.field(field);
    final T? value;
    try {
      value = read();
    } catch (error) {
      if (UnsetMember.isCausedBy(error)) return;
      if (!JsonMismatch.isCausedBy(error)) rethrow;
      return at.refused(T);
    }
    at.check(value, constraints);
  }

  void nested<T extends Object>(
    String field,
    T? Function() read,
    ValueCheck<T> check,
  ) {
    final T? value;
    try {
      value = read();
    } catch (_) {
      return;
    }
    _at(_report.field(field)).visit(value, check);
  }

  void visit<T extends Object>(T? value, ValueCheck<T> check) {
    if (value == null || _report.isFull || !_visited.add(value)) return;
    if (_report.isTooDeep) return _report.tooDeep();
    check(value, this);
  }

  Inspection _at(FieldReport report) => Inspection._(report, _visited);
}
