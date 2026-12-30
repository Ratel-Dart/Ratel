import 'package:analyzer/dart/element/type.dart';

import '../analysis/json_types.dart';
import '../analysis/nested_types.dart';
import '../model/scanned_inspection.dart';
import 'call_emitter.dart';
import 'constraint_emitter.dart';
import 'dart_literal.dart';
import 'import_allocator.dart';
import 'name_allocator.dart';
import 'type_emitter.dart';

final class InspectionEmitter {
  InspectionEmitter({
    required TypeEmitter types,
    required NameAllocator names,
    required List<ScannedInspection> inspections,
  })  : _types = types,
        _inspections = inspections,
        _names = {
          for (final inspection in inspections)
            JsonTypes.key(inspection.type):
                names.allocate(['check', ...JsonTypes.words(inspection.type)]),
        };

  final TypeEmitter _types;
  final List<ScannedInspection> _inspections;
  final Map<String, String> _names;

  static const _inspection = '${ImportAllocator.runtimePrefix}.Inspection';

  String? nameOf(InterfaceType type) => _names[JsonTypes.key(type)];

  Iterable<String> emit() => _inspections.map(_emit);

  String _emit(ScannedInspection inspection) {
    final checks = StringBuffer();
    for (final MapEntry(key: name, value: constraints)
        in inspection.constraints.entries) {
      checks.write(_statement('check', [
        DartLiteral.string(name),
        '() => value.$name',
        'const ${ConstraintEmitter.list(constraints, _types)}',
      ]));
    }
    if (inspection.contents case final contents?) {
      checks.writeln('    ${_check(contents)}(value, inspection);');
    }
    for (final field in inspection.nested) {
      checks.write(_statement('nested', [
        DartLiteral.string(field.name),
        '() => value.${field.name}',
        _check(field.type),
      ]));
    }
    return '  static void ${nameOf(inspection.type)}(\n'
        '    ${_types.nonNullable(inspection.type)} value,\n'
        '    $_inspection inspection,\n'
        '  ) {\n'
        '$checks'
        '  }\n';
  }

  String _check(DartType type) {
    final item = NestedTypes.itemOf(type);
    if (item != null) return '$_inspection.items(${_check(item)})';
    final value = NestedTypes.valueOf(type);
    if (value != null) return '$_inspection.entries(${_check(value)})';
    final dto = NestedTypes.dtoIn(type);
    final name = dto == null ? null : nameOf(dto);
    if (name == null) {
      throw StateError('No check was planned for ${type.getDisplayString()}.');
    }
    return name;
  }

  static String _statement(String method, List<String> arguments) {
    final call = CallEmitter.emit(
      'inspection.$method',
      arguments,
      indent: 4,
      reserved: 1,
    );
    return '    $call;\n';
  }
}
