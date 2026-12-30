import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../model/scanned_constraint.dart';
import '../model/scanned_field.dart';
import 'constraint_annotations.dart';
import 'constraint_checks.dart';
import 'dto_constraints.dart';
import 'dto_reporter.dart';
import 'json_types.dart';

final class ConstraintCollector {
  ConstraintCollector(this._reporter);

  final DtoReporter _reporter;

  Map<String, List<ScannedConstraint>> collect(
    InterfaceType type,
    List<ScannedField> properties,
    List<ConstructorElement> constructors,
    List<String> path,
    Map<String, DartType> checked,
  ) {
    final element = type.element;
    final key = JsonTypes.key(type);
    final label = [...path, '${element.name}'].join(' -> ');
    for (final constraint in ConstraintAnnotations.on([element])) {
      _reporter.report(
        element,
        DiagnosticCodes.constraintMisplaced,
        '$label is a class marked ${constraint.source}, but Ratel checks '
        'constraints on fields and route parameters. Move it to a field.',
        subject: '$key ${constraint.source}',
      );
    }
    final constraints = DtoConstraints.of(type, properties, constructors);
    for (final MapEntry(key: name, value: found) in constraints.entries) {
      final target = checked[name];
      for (final constraint in found) {
        final problem = target == null
            ? (
                code: DiagnosticCodes.constraintMisplaced,
                message: '$label.$name is marked ${constraint.source}, but '
                    'Ratel never sets it from JSON, so nothing would check '
                    'it. Move the constraint to a public field that the '
                    'constructor sets, or remove it.',
              )
            : ConstraintChecks.problem(
                constraint,
                '$label.$name',
                target,
                element.library.typeSystem,
              );
        if (problem == null) continue;
        _reporter.report(
          constraint.element,
          problem.code,
          problem.message,
          subject: '$key.$name ${constraint.source}',
        );
      }
    }
    final strays =
        DtoConstraints.strays(type, properties, constructors, constraints);
    for (final constraint in strays) {
      final parameter = constraint.element;
      final place = '${parameter.enclosingElement?.name}(${parameter.name})';
      _reporter.report(
        parameter,
        DiagnosticCodes.constraintMisplaced,
        '$label.$place is marked ${constraint.source}, but Ratel does not check '
        'the parameters of that constructor. Move the constraint to a public '
        'field, or remove it.',
        subject: '$key.$place ${constraint.source}',
      );
    }
    return constraints;
  }
}
