import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/scanned_constraint.dart';
import 'ratel_annotations.dart';

abstract final class ConstraintAnnotations {
  static List<ScannedConstraint> on(Iterable<Element> elements) {
    final found = <ScannedConstraint>[];
    for (final element in elements) {
      for (final annotation in element.metadata.annotations) {
        final value = annotation.computeConstantValue();
        final target = _target(value?.type);
        if (value == null || target == null) continue;
        if (found.any((constraint) => constraint.value == value)) continue;
        found.add(ScannedConstraint(
          element: element,
          value: value,
          target: target,
          source: annotation.toSource(),
        ));
      }
    }
    return found;
  }

  static DartType? _target(DartType? type) {
    if (type is! InterfaceType) return null;
    for (final candidate in [type, ...type.allSupertypes]) {
      if (RatelAnnotations.isRatelType(candidate, 'Constraint')) {
        return candidate.typeArguments.first;
      }
    }
    return null;
  }
}
