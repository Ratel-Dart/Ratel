import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

final class ScannedDependency {
  const ScannedDependency({
    required this.element,
    required this.type,
    required this.isNullable,
    this.defaultValue,
    this.isInjected = true,
  });

  final FormalParameterElement element;
  final DartType type;
  final bool isNullable;
  final DartObject? defaultValue;
  final bool isInjected;

  bool get isRequired => !isNullable && defaultValue == null;
}
