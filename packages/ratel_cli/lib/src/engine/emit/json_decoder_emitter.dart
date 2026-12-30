import 'package:analyzer/dart/element/type.dart';

import '../analysis/json_types.dart';
import '../model/construction_plan.dart';
import '../model/constructor_argument.dart';
import '../model/json_kind.dart';
import '../model/scanned_constraint.dart';
import '../model/scanned_dto.dart';
import '../model/scanned_field.dart';
import 'call_emitter.dart';
import 'constant_emitter.dart';
import 'constraint_emitter.dart';
import 'dart_literal.dart';
import 'import_allocator.dart';
import 'inspection_emitter.dart';
import 'json_expression_emitter.dart';
import 'type_emitter.dart';

final class JsonDecoderEmitter {
  JsonDecoderEmitter({
    required TypeEmitter types,
    required JsonExpressionEmitter expressions,
    required InspectionEmitter inspections,
  })  : _types = types,
        _expressions = expressions,
        _inspections = inspections;

  final TypeEmitter _types;
  final JsonExpressionEmitter _expressions;
  final InspectionEmitter _inspections;

  static const _fields = '${ImportAllocator.runtimePrefix}.JsonFields fields';

  String emit(ScannedDto dto, String name) {
    final type = _types.nonNullable(dto.type);
    final plan = dto.decoding;
    if (plan == null) return _converted(dto, type, name);
    final reads = StringBuffer();
    for (final argument in plan.arguments) {
      final property = argument.property;
      if (property == null) continue;
      reads.write(_local(property, _argument(argument, property, dto)));
    }
    for (final field in plan.assignments) {
      reads.write(_local(field.name, _assignment(field, dto)));
    }
    final instance = _instance(plan, type);
    if (reads.isEmpty) {
      return '  static $type $name($_fields) =>\n      $instance;\n';
    }
    final opening = '  static $type? $name($_fields) {\n'
        '$reads'
        '    if (fields.hasErrors) return null;\n';
    if (plan.assignments.isEmpty) return '$opening    return $instance;\n  }\n';
    final assignments = StringBuffer();
    for (final field in plan.assignments) {
      assignments.write(_assign(field, dto.constraints[field.name]));
    }
    return '$opening'
        '    final value = $instance;\n'
        '$assignments'
        '    return value;\n'
        '  }\n';
  }

  String _converted(ScannedDto dto, String type, String name) {
    final built = '$type.fromJson(fields.json)';
    final check = _inspections.nameOf(dto.type);
    final value = check == null
        ? built
        : CallEmitter.emit(
            'fields.inspected',
            [built, check],
            indent: 6,
            reserved: 1,
          );
    return '  static $type $name($_fields) =>\n      $value;\n';
  }

  String _instance(ConstructionPlan plan, String type) {
    if (plan.arguments.isEmpty) return '$type()';
    final arguments = StringBuffer();
    for (final argument in plan.arguments) {
      final property = argument.property;
      final value = property == null
          ? _fallback(argument) ?? 'null'
          : _valueOf(property, argument.type);
      final named = argument.isNamed ? '${argument.name}: ' : '';
      arguments.writeln('      $named$value,');
    }
    return '$type(\n$arguments    )';
  }

  String _argument(
    ConstructorArgument argument,
    String property,
    ScannedDto dto,
  ) {
    final fallback = _fallback(argument);
    final type = argument.type;
    if (JsonTypes.isNullable(type)) {
      return _read('optional', type, property, dto, absent: fallback);
    }
    if (fallback == null) return _read('required', type, property, dto);
    return _read('defaulted', type, property, dto, fallback: fallback);
  }

  String _assignment(ScannedField field, ScannedDto dto) {
    final method = switch (field) {
      _ when JsonTypes.isNullable(field.type) => 'optional',
      ScannedField(startsUnset: true) => 'required',
      _ => 'given',
    };
    return _read(method, field.type, field.name, dto);
  }

  String _assign(ScannedField field, List<ScannedConstraint>? constraints) {
    final name = field.name;
    final assignment = 'value.$name = ${_valueOf(name, field.type)};';
    if (field.startsUnset) return '    $assignment\n';
    final key = DartLiteral.string(name);
    if (constraints == null) return '    if (fields.has($key)) $assignment\n';
    final check = CallEmitter.emit(
      'fields.check',
      [key, 'value.$name', _const(constraints)],
      indent: 6,
      reserved: 1,
    );
    return '    if (fields.has($key)) {\n'
        '      $assignment\n'
        '    } else {\n'
        '      $check;\n'
        '    }\n';
  }

  String _read(
    String method,
    DartType type,
    String property,
    ScannedDto dto, {
    String? fallback,
    String? absent,
  }) {
    final constraints = dto.constraints[property];
    final widened = (fallback ?? absent) != null &&
        JsonTypes.kind(type) == JsonKind.iterable;
    return CallEmitter.emit(
      'fields.$method${widened ? '<${_types.nonNullable(type)}>' : ''}',
      [
        DartLiteral.string(property),
        _expressions.reader(type),
        if (fallback != null) fallback,
        if (absent != null) 'absent: $absent',
        if (constraints != null) 'constraints: ${_const(constraints)}',
      ],
      indent: 4,
      reserved: _localName(property).length + 'final  = ;'.length,
    );
  }

  String? _fallback(ConstructorArgument argument) {
    final value = argument.defaultValue;
    if (value == null || value.isNull) return null;
    if (argument.isRequired && argument.property != null) return null;
    return ConstantEmitter.emit(value, _types.emit);
  }

  String _const(List<ScannedConstraint> constraints) =>
      'const ${ConstraintEmitter.list(constraints, _types)}';

  static String _local(String property, String value) =>
      '    final ${_localName(property)} = $value;\n';

  static String _valueOf(String property, DartType type) =>
      '${_localName(property)}${JsonTypes.isNullable(type) ? '' : '!'}';

  static String _localName(String property) => '${property}Value';
}
