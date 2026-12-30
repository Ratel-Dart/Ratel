import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../analysis/nameable_types.dart';
import 'dart_literal.dart';

abstract final class ConstantEmitter {
  static bool canEmit(DartObject value) => emit(value, (_) => '') != null;

  static String? emit(
    DartObject value,
    String Function(DartType type) name, {
    bool isConst = true,
  }) =>
      _emit(value, name, isConst: isConst);

  static String? _emit(
    DartObject value,
    String Function(DartType type) name, {
    required bool isConst,
  }) {
    if (!value.hasKnownValue) return null;
    if (value.isNull) return 'null';
    final type = value.type;
    if (type is! InterfaceType || !NameableTypes.canName(type)) return null;
    final keyword = isConst ? 'const ' : '';
    if (type.isDartCoreBool) return value.toBoolValue()?.toString();
    if (type.isDartCoreInt) return value.toIntValue()?.toString();
    if (type.isDartCoreDouble) return _double(value.toDoubleValue());
    if (type.isDartCoreString) {
      final text = value.toStringValue();
      return text == null ? null : DartLiteral.string(text);
    }
    final element = type.element;
    if (element is EnumElement) {
      final index = value.getField('index')?.toIntValue();
      final constants = element.constants;
      if (index == null || index < 0 || index >= constants.length) return null;
      final constant = constants[index];
      if (constant.isPrivate) return null;
      return '${name(type).split('<').first}.${constant.name}';
    }
    if (type.isDartCoreList || type.isDartCoreSet) {
      final items = type.isDartCoreList
          ? value.toListValue()
          : value.toSetValue()?.toList();
      final emitted = _all(items, name);
      if (emitted == null) return null;
      final open = type.isDartCoreList ? '[' : '{';
      final close = type.isDartCoreList ? ']' : '}';
      return '$keyword<${name(type.typeArguments.first)}>'
          '$open${emitted.join(', ')}$close';
    }
    if (type.isDartCoreMap) {
      final entries = value.toMapValue();
      if (entries == null) return null;
      final emitted = <String>[];
      for (final MapEntry(:key, :value) in entries.entries) {
        if (key == null || value == null) return null;
        final k = _emit(key, name, isConst: false);
        final v = _emit(value, name, isConst: false);
        if (k == null || v == null) return null;
        emitted.add('$k: $v');
      }
      return '$keyword<${name(type.typeArguments.first)}, '
          '${name(type.typeArguments.last)}>{${emitted.join(', ')}}';
    }
    final created = _instance(value.constructorInvocation, type, name);
    return created == null ? null : '$keyword$created';
  }

  static String? _instance(
    ConstructorInvocation? invocation,
    InterfaceType type,
    String Function(DartType type) name,
  ) {
    if (invocation == null) return null;
    final constructor = invocation.constructor;
    if (constructor.isPrivate) return null;
    if (constructor.enclosingElement.baseElement != type.element) return null;
    final isErased = constructor.formalParameters
        .any((parameter) => NameableTypes.isErased(parameter.type));
    if (isErased) return null;
    final positional = _all(invocation.positionalArguments, name);
    final named = _all(invocation.namedArguments.values.toList(), name);
    if (positional == null || named == null) return null;
    final arguments = [
      ...positional,
      for (final (index, label) in invocation.namedArguments.keys.indexed)
        '$label: ${named[index]}',
    ];
    final selector =
        constructor.name == 'new' ? '' : '.${constructor.name ?? ''}';
    return '${name(type)}$selector(${arguments.join(', ')})';
  }

  static List<String>? _all(
    List<DartObject>? items,
    String Function(DartType type) name,
  ) {
    if (items == null) return null;
    final emitted = <String>[];
    for (final item in items) {
      final text = _emit(item, name, isConst: false);
      if (text == null) return null;
      emitted.add(text);
    }
    return emitted;
  }

  static String? _double(double? value) {
    if (value == null) return null;
    if (value.isNaN) return 'double.nan';
    if (value == double.infinity) return 'double.infinity';
    if (value == double.negativeInfinity) return 'double.negativeInfinity';
    return value.toString();
  }
}
