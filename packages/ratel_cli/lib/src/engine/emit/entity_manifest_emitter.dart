import 'package:analyzer/dart/element/type.dart';

import '../../project/project_runtimes.dart';
import '../analysis/column_types.dart';
import '../analysis/element_queries.dart';
import '../model/column_kind.dart';
import '../model/constructor_argument.dart';
import '../model/relation_kind.dart';
import '../model/scanned_column.dart';
import '../model/scanned_entity.dart';
import '../model/scanned_relation.dart';
import 'constant_emitter.dart';
import 'dart_literal.dart';
import 'import_allocator.dart';
import 'import_uris.dart';
import 'name_allocator.dart';
import 'type_emitter.dart';

final class EntityManifestEmitter {
  EntityManifestEmitter(ImportUris uris)
      : _imports = ImportAllocator(
          uris,
          runtimes: const ProjectRuntimes(framework: false, orm: true),
        ) {
    _types = TypeEmitter(_imports);
  }

  static const className = 'RatelEntityManifest';
  static const file = 'ratel_entity_manifest.dart';

  final ImportAllocator _imports;
  late final TypeEmitter _types;
  final NameAllocator _names = NameAllocator();
  final List<String> _members = [];

  static const _o = ImportAllocator.ormPrefix;
  static final _typedData = Uri.parse('dart:typed_data');

  String emit(List<ScannedEntity> entities) {
    final definitions = [for (final entity in entities) _definition(entity)];
    final body = StringBuffer()
      ..writeln('abstract final class $className {')
      ..writeln(
          '  static const $_o.EntityManifest manifest = $_o.EntityManifest(')
      ..writeln('    entities: [')
      ..writeAll(definitions)
      ..writeln('    ],')
      ..writeln('  );');
    for (final member in _members) {
      body
        ..writeln()
        ..write(member);
    }
    body.writeln('}');
    return '${_imports.directives().join('\n\n')}\n\n$body';
  }

  String _definition(ScannedEntity entity) {
    final type = _types.nonNullable(entity.element.thisType);
    final fromRow = _names.allocate([entity.name, 'FromRow']);
    final toRow = _names.allocate([entity.name, 'ToRow']);
    _members
      ..add(_fromRow(entity, type, fromRow))
      ..add(_toRow(entity, type, toRow));
    final buffer = StringBuffer()
      ..writeln('      $_o.EntityDefinition<$type>(')
      ..writeln('        name: ${DartLiteral.string(entity.name)},');
    final table = entity.table;
    if (table != null) {
      buffer.writeln('        table: ${DartLiteral.string(table)},');
    }
    buffer.writeln('        columns: [');
    for (final column in entity.columns) {
      final name = column.name;
      final parts = [
        'field: ${DartLiteral.string(column.field)}',
        if (name != null) 'name: ${DartLiteral.string(name)}',
        if (column.isId) 'isId: true',
      ];
      buffer.writeln('          $_o.ColumnDefinition(${parts.join(', ')}),');
    }
    buffer.writeln('        ],');
    if (entity.relations.isNotEmpty) {
      buffer.writeln('        relations: [');
      for (final relation in entity.relations) {
        final parts = [
          'kind: $_o.RelationKind.${relation.kind.name}',
          'field: ${DartLiteral.string(relation.field)}',
          'key: ${DartLiteral.string(relation.key)}',
          'target: ${_target(relation)}',
        ];
        buffer
            .writeln('          $_o.RelationDefinition(${parts.join(', ')}),');
      }
      buffer.writeln('        ],');
    }
    buffer
      ..writeln('        fromRow: $fromRow,')
      ..writeln('        toRow: $toRow,')
      ..writeln('      ),');
    return buffer.toString();
  }

  String _fromRow(ScannedEntity entity, String type, String name) {
    final readers = <String?, String Function(DartType target)>{
      for (final column in entity.columns)
        column.field: (target) => _read(target, column),
      for (final relation in entity.relations)
        relation.field: (target) => _load(target, relation),
    };
    final plan = entity.construction;
    final arguments = StringBuffer();
    for (final argument in plan.arguments) {
      final named = argument.isNamed ? '${argument.name}: ' : '';
      arguments.writeln('        $named${_argument(argument, readers)},');
    }
    final created =
        plan.arguments.isEmpty ? '$type()' : '$type(\n$arguments      )';
    final cascades = StringBuffer();
    for (final field in plan.assignments) {
      final read = readers[field.name];
      if (read == null) continue;
      cascades.write('\n        ..${field.name} = ${read(field.type)}');
    }
    return '  static $type $name($_o.EntityRow row) =>\n'
        '      $created$cascades;\n';
  }

  String _argument(
    ConstructorArgument argument,
    Map<String?, String Function(DartType target)> readers,
  ) {
    final read = readers[argument.property];
    if (read != null) return read(argument.type);
    final value = argument.defaultValue;
    if (value == null) return 'null';
    return ConstantEmitter.emit(value, _types.emit) ?? 'null';
  }

  String _read(DartType target, ScannedColumn column) {
    var kind = ColumnTypes.kind(target);
    var type = target;
    if (kind == ColumnKind.unsupported) {
      kind = column.kind;
      type = column.type;
    }
    final method = _isNullable(target) ? '${kind.name}OrNull' : kind.name;
    final field = DartLiteral.string(column.field);
    if (kind == ColumnKind.enumeration) {
      return 'row.$method($field, ${_types.nonNullable(type)}.values)';
    }
    return 'row.$method($field)';
  }

  String _load(DartType target, ScannedRelation relation) {
    final method = switch (relation.kind) {
      RelationKind.manyToOne => 'entityOrNull',
      RelationKind.oneToMany =>
        _isNullable(target) ? 'entitiesOrNull' : 'entities',
    };
    return 'row.$method<${_target(relation)}>'
        '(${DartLiteral.string(relation.field)})';
  }

  String _target(ScannedRelation relation) =>
      _types.nonNullable(relation.target.thisType);

  static bool _isNullable(DartType target) =>
      target is DynamicType || ColumnTypes.isNullable(target);

  String _toRow(ScannedEntity entity, String type, String name) {
    final entries = StringBuffer();
    for (final column in entity.columns) {
      final key = DartLiteral.string(column.field);
      entries.writeln('        $key: ${_write(column)},');
    }
    return '  static Map<String, Object?> $name($type entity) =>\n'
        '      <String, Object?>{\n'
        '$entries'
        '      };\n';
  }

  String _write(ScannedColumn column) {
    final source = 'entity.${column.field}';
    final nullable = ColumnTypes.isNullable(column.type);
    if (column.kind == ColumnKind.bytes && column.type.isDartCoreList) {
      final bytes = '${_imports.prefixFor(_typedData)}.Uint8List';
      final cases = [
        if (nullable) 'null => null',
        'final $bytes value => value',
        'final value => $bytes.fromList(value)',
      ];
      return 'switch ($source) { ${cases.join(', ')} }';
    }
    if (column.kind != ColumnKind.enumeration) return source;
    String named(String value) => ElementQueries.declaresName(column.type)
        ? 'EnumName($value).name'
        : '$value.name';
    if (!nullable) return named(source);
    return 'switch ($source) { null => null, final value => ${named('value')} }';
  }
}
