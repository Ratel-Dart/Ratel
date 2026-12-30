import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../emit/constant_emitter.dart';
import '../model/scanned_constraint.dart';
import 'constant_values.dart';
import 'ratel_annotations.dart';

abstract final class ConstraintChecks {
  static ({String code, String message})? problem(
    ScannedConstraint constraint,
    String subject,
    DartType type,
    TypeSystem types,
  ) {
    if (type is InvalidType) return null;
    final expected = _mismatch(constraint, types.promoteToNonNull(type), types);
    if (expected != null) {
      return (
        code: DiagnosticCodes.constraintUnsupportedType,
        message: '$subject has type ${type.getDisplayString()}, but '
            '${constraint.source} checks only $expected. Remove the '
            'annotation or change the type.',
      );
    }
    final impossible = _impossible(constraint.value);
    if (impossible != null) {
      return (
        code: DiagnosticCodes.constraintInvalidArgument,
        message: '$subject is marked ${constraint.source}, but $impossible',
      );
    }
    if (ConstantEmitter.canEmit(constraint.value)) return null;
    return (
      code: DiagnosticCodes.constraintNotCopyable,
      message: '$subject is marked ${constraint.source}, which Ratel cannot '
          'copy into generated code. Make the constraint class and its '
          'constructor public, and pass it only numbers, strings, booleans, '
          'public enum values, collections of those or other public const '
          'objects.',
    );
  }

  static String? _mismatch(
    ScannedConstraint constraint,
    DartType type,
    TypeSystem types,
  ) {
    if (_isBuiltIn(constraint.value, 'Size')) {
      return _hasSize(type) ? null : 'a String, an Iterable or a Map';
    }
    final target = constraint.target;
    if (target.isDartCoreObject || types.isSubtypeOf(type, target)) return null;
    return target.getDisplayString();
  }

  static bool _hasSize(DartType type) =>
      type is InterfaceType &&
      [type, ...type.allSupertypes].any((candidate) =>
          candidate.isDartCoreString ||
          candidate.isDartCoreIterable ||
          candidate.isDartCoreMap);

  static String? _impossible(DartObject value) {
    if (_isBuiltIn(value, 'Size')) return _impossibleSize(value);
    if (_isBuiltIn(value, 'Matches')) return _invalidPattern(value);
    return null;
  }

  static String? _impossibleSize(DartObject value) {
    final min = value.getField('min')?.toIntValue();
    final max = value.getField('max')?.toIntValue();
    if (min != null && min < 0 || max != null && max < 0) {
      return 'a size is never negative. Use 0 or more.';
    }
    if (min != null && max != null && max < min) {
      return 'no value has a size of at least $min and at most $max. Make max '
          'at least as large as min.';
    }
    return null;
  }

  static String? _invalidPattern(DartObject value) {
    final pattern = ConstantValues.string(value, 'pattern');
    if (pattern == null) return null;
    try {
      RegExp(pattern, unicode: true);
      return null;
    } on FormatException catch (error) {
      return 'its pattern is not a valid regular expression '
          '(${error.message}). Fix the pattern.';
    }
  }

  static bool _isBuiltIn(DartObject value, String name) {
    final type = value.type;
    return type != null && RatelAnnotations.isRatelType(type, name);
  }
}
