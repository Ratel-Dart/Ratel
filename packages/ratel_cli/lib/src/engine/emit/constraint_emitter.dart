import '../model/scanned_constraint.dart';
import 'constant_emitter.dart';
import 'type_emitter.dart';

abstract final class ConstraintEmitter {
  static String list(List<ScannedConstraint> constraints, TypeEmitter types) =>
      '[${constraints.map((constraint) => _emit(constraint, types)).join(', ')}]';

  static String _emit(ScannedConstraint constraint, TypeEmitter types) {
    final emitted =
        ConstantEmitter.emit(constraint.value, types.emit, isConst: false);
    if (emitted == null) {
      throw StateError('No const expression for ${constraint.source}.');
    }
    return emitted;
  }
}
