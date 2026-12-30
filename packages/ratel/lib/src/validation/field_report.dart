import '../exceptions/bad_request_exception.dart';
import '../exceptions/validation_exception.dart';
import 'constraint.dart';
import 'field_error.dart';
import 'field_error_log.dart';
import 'field_path.dart';

final class FieldReport {
  FieldReport() : this._(const FieldPath.root(), FieldErrorLog());

  FieldReport._(this._path, this._log);

  final FieldPath _path;
  final FieldErrorLog _log;

  int get mark => _log.errors.length;

  bool get isFull => _log.isFull;

  bool get isTooDeep => _path.depth > FieldPath.maxDepth;

  bool failedSince(int mark) => isFull || _log.errors.length > mark;

  FieldReport field(String name) =>
      FieldReport._(FieldPath.field(_path, name), _log);

  FieldReport item(int index) =>
      FieldReport._(FieldPath.item(_path, index), _log);

  FieldReport entry(String key) =>
      FieldReport._(FieldPath.entry(_path, key), _log);

  Null missing() => _add('required', 'is required');

  Null mistyped(String expected) => _add('type', 'must be $expected');

  Null tooDeep() => _add(
        'depth',
        'must not be nested more than ${FieldPath.maxDepth} levels deep',
      );

  Null refused(Type type) {
    mistyped('a valid $type');
    _log.unwound(_path.depth);
  }

  Null refusedBody(Type type) {
    _log.refusal = 'Request body does not match $type';
  }

  Null include(ValidationException failure) {
    for (final error in failure.errors) {
      field(error.field)._add(error.rule, error.message);
    }
    _log.unwound(_path.depth);
  }

  void check(Object? value, List<Constraint> constraints) {
    if (value == null) return;
    for (final constraint in constraints) {
      if (_isValid(constraint, value)) continue;
      _add(constraint.rule, constraint.message ?? constraint.defaultMessage);
    }
  }

  void verify() {
    final refusal = _log.refusal;
    if (_log.errors.isEmpty) {
      if (refusal == null) return;
      throw BadRequestException(refusal);
    }
    final errors = List<FieldError>.unmodifiable(_log.errors);
    throw refusal == null
        ? ValidationException(errors)
        : ValidationException(errors, refusal);
  }

  Null _add(String rule, String message) {
    if (isFull) return;
    _log.errors.add(FieldError(field: '$_path', rule: rule, message: message));
  }

  bool _isValid(Constraint constraint, Object value) {
    try {
      return constraint.isValid(value);
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        StateError(
          'The constraint ${constraint.runtimeType} threw while it checked '
          '"$_path": $error',
        ),
        stackTrace,
      );
    }
  }
}
