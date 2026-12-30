import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

final class ScannedConstraint {
  const ScannedConstraint({
    required this.element,
    required this.value,
    required this.target,
    required this.source,
  });

  final Element element;
  final DartObject value;
  final DartType target;
  final String source;
}
