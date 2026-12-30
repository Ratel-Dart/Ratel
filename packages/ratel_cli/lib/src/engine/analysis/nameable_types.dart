import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'sdk_libraries.dart';

abstract final class NameableTypes {
  static bool canName(DartType type) {
    if (aliasOf(type) != null) return true;
    return switch (type) {
      InterfaceType() =>
        _canImport(type.element) && type.typeArguments.every(canName),
      RecordType() => [
          ...type.positionalFields,
          ...type.namedFields,
        ].every((field) => canName(field.type)),
      FunctionType() => type.typeParameters.isEmpty &&
          canName(type.returnType) &&
          type.formalParameters.every((parameter) => canName(parameter.type)),
      _ => true,
    };
  }

  static InstantiatedTypeAliasElement? aliasOf(DartType type) {
    final alias = type.alias;
    if (alias == null || !_canImport(alias.element)) return null;
    return alias.typeArguments.every(canName) ? alias : null;
  }

  static bool isErased(DartType type) =>
      type is InterfaceType &&
      (type.element is ExtensionTypeElement ||
          type.typeArguments.any(isErased));

  static bool _canImport(Element element) {
    final library = element.library;
    return element.isPublic &&
        library != null &&
        SdkLibraries.importOf(library.uri, element.name) != null;
  }
}
