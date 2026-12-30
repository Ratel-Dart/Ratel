import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/json_kind.dart';
import 'json_types.dart';

abstract final class NestedTypes {
  static DartType? itemOf(DartType type) => type is InterfaceType
      ? _argument(type, type.element.library.typeProvider.iterableElement)
      : null;

  static DartType? valueOf(DartType type) => type is InterfaceType
      ? _argument(type, type.element.library.typeProvider.mapElement)
      : null;

  static InterfaceType? dtoIn(DartType type) {
    final inner = itemOf(type) ?? valueOf(type);
    if (inner != null) return dtoIn(inner);
    return JsonTypes.kind(type) == JsonKind.dto
        ? JsonTypes.nonNullable(type as InterfaceType)
        : null;
  }

  static DartType? _argument(InterfaceType type, InterfaceElement container) {
    final argument = type.asInstanceOf(container)?.typeArguments.last;
    return type.typeArguments.contains(argument) ? argument : null;
  }
}
