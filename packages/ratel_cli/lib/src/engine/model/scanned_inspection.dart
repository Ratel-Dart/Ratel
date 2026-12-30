import 'package:analyzer/dart/element/type.dart';

import 'scanned_constraint.dart';
import 'scanned_field.dart';

final class ScannedInspection {
  const ScannedInspection({
    required this.type,
    required this.constraints,
    required this.nested,
    this.contents,
  });

  final InterfaceType type;
  final Map<String, List<ScannedConstraint>> constraints;
  final List<ScannedField> nested;
  final InterfaceType? contents;
}
