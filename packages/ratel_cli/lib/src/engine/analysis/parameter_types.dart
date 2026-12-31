import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/json_kind.dart';
import '../model/parameter_source.dart';
import '../model/scanned_parameter.dart';
import 'json_types.dart';
import 'nameable_types.dart';

abstract final class ParameterTypes {
  static const _textSources = {
    ParameterSource.path,
    ParameterSource.query,
    ParameterSource.header,
    ParameterSource.cookie,
  };

  static const _readable = {
    JsonKind.integer,
    JsonKind.real,
    JsonKind.number,
    JsonKind.string,
    JsonKind.boolean,
    JsonKind.dateTime,
    JsonKind.uri,
    JsonKind.bigInt,
    JsonKind.opaque,
  };

  static DartType withoutAlias(DartType type) {
    if (type is! InterfaceType) return type;
    final plain = JsonTypes.nonNullable(type);
    return NameableTypes.canName(plain) ? plain : type;
  }

  static InterfaceType? enumOf(ScannedParameter parameter) {
    if (!_textSources.contains(parameter.source)) return null;
    final type = parameter.type.extensionTypeErasure;
    return type is InterfaceType && type.element is EnumElement ? type : null;
  }

  static String? problem(ScannedParameter parameter, LibraryElement library) {
    if (!_textSources.contains(parameter.source)) return null;
    final type = parameter.type;
    final enumeration = enumOf(parameter);
    final isReadable = enumeration == null
        ? _isReadable(type.extensionTypeErasure, library)
        : enumeration.typeArguments.isEmpty;
    if (!isReadable) {
      return 'cannot be read from the text of a request. Use String, int, '
          'double, num, bool, DateTime, Uri, BigInt or an enum without type '
          'parameters, or take a String and convert it in the route';
    }
    if (!NameableTypes.canName(type)) {
      return 'is private, so the generated route table cannot name it. Make it '
          'public';
    }
    if (enumeration == null || NameableTypes.canName(enumeration)) return null;
    return 'stands for a private enum, so the generated route table cannot '
        'read its values. Make the enum public';
  }

  static bool _isReadable(DartType type, LibraryElement library) =>
      _readable.contains(JsonTypes.kind(type)) ||
      library.typeSystem.isSubtypeOf(library.typeProvider.stringType, type);
}
