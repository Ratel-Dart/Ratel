import 'package:analyzer/dart/element/element.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../model/entity_fields.dart';
import '../model/relation_kind.dart';
import '../model/scanned_column.dart';
import '../model/scanned_relation.dart';
import 'column_types.dart';
import 'element_queries.dart';
import 'orm_annotations.dart';
import 'relation_scanner.dart';
import 'sql_names.dart';

abstract final class RelationChecks {
  static void check(
    Map<InterfaceElement, EntityFields> entities,
    void Function(
      Element element,
      String code,
      String message, {
      String scope,
    }) report,
  ) {
    for (final MapEntry(key: owner, value: fields) in entities.entries) {
      for (final relation in fields.relations) {
        final target = entities[relation.target];
        if (target == null) continue;
        final (holder, columns, referenced, ids) = switch (relation.kind) {
          RelationKind.manyToOne => (owner, fields, relation.target, target),
          RelationKind.oneToMany => (relation.target, target, owner, fields),
        };
        final id = ids.ids.length == 1 ? ids.ids.single : null;
        final problem = _problem(
          relation,
          holder: holder,
          columns: columns,
          referenced: referenced,
          id: id,
        );
        if (problem == null) continue;
        final key = columns.column(relation.key);
        report(
          relation.element,
          DiagnosticCodes.entityRelationKey,
          '${owner.name}.${relation.field} $problem.',
          scope: '${relation.key} ${key?.type} ${id?.type}',
        );
      }
    }
  }

  static String? _problem(
    ScannedRelation relation, {
    required InterfaceElement holder,
    required EntityFields columns,
    required InterfaceElement referenced,
    required ScannedColumn? id,
  }) {
    final key = relation.key;
    final label = '${holder.name}.$key';
    final declared = _declared(holder, key);
    final clash = columns.relation(key);
    if (clash != null ||
        (declared != null && RelationScanner.isRelation(declared))) {
      final holds = clash?.kind == RelationKind.manyToOne &&
              columns.column(clash!.key) != null
          ? clash.key
          : null;
      return 'looks for its foreign key in $label, but that is a relation, not '
          'a column. Name the field that holds the key with '
          '${_named(relation.kind, holds)}';
    }
    final typeSystem = holder.library.typeSystem;
    final expected = id == null
        ? ''
        : typeSystem.promoteToNonNull(id.type).getDisplayString();
    final column = columns.column(key);
    if (column == null) {
      final type = id == null ? '' : ' of type $expected';
      final mapped = _mapped(columns, key);
      if (mapped != null) {
        return 'looks for its foreign key in $label, but that is the column of '
            'the field $mapped. Name the field with '
            '${_named(relation.kind, mapped)}';
      }
      final other =
          _named(relation.kind, _inverse(relation, columns, referenced));
      if (declared == null) {
        return 'needs its foreign key in $label, but ${holder.name} has no '
            'such column. Add a field $key$type to '
            '${_declaring(relation, holder)}, or name the field that holds '
            'the key with $other';
      }
      if (OrmAnnotations.has(declared, OrmAnnotations.transient)) {
        return 'looks for its foreign key in $label, but that field is marked '
            '@Transient(), so it is not a column. Remove @Transient() from '
            'it, or name the field that holds the key with $other';
      }
      return 'looks for its foreign key in $label, but that is not a column. '
          'Make it a public instance field$type, or name the field that holds '
          'the key with $other';
    }
    if (id == null ||
        ColumnTypes.isUnresolved(column.type) ||
        ColumnTypes.isUnresolved(id.type)) {
      return null;
    }
    if (ColumnTypes.matches(typeSystem, column.type, id.type)) return null;
    final suffix = ColumnTypes.isNullable(column.type) ? '?' : '';
    return 'matches $label, of type ${column.type.getDisplayString()}, with '
        'the id ${referenced.name}.${id.field}, of type '
        '${id.type.getDisplayString()}. Declare $label as $expected$suffix';
  }

  static FieldElement? _declared(InterfaceElement holder, String key) =>
      ElementQueries.lineage(holder.thisType)
          .expand((level) => level.element.fields)
          .where((field) => field.name == key)
          .lastOrNull;

  static String? _mapped(EntityFields columns, String name) => columns.columns
      .where((column) => (column.name ?? SqlNames.of(column.field)) == name)
      .firstOrNull
      ?.field;

  static String _declaring(
    ScannedRelation relation,
    InterfaceElement holder,
  ) =>
      switch (relation.kind) {
        RelationKind.manyToOne => relation.element.enclosingElement.name ?? '',
        RelationKind.oneToMany => holder.name ?? '',
      };

  static String? _inverse(
    ScannedRelation relation,
    EntityFields columns,
    InterfaceElement referenced,
  ) {
    if (relation.kind == RelationKind.manyToOne) return null;
    final keys = {
      for (final candidate in columns.relations)
        if (candidate.kind == RelationKind.manyToOne &&
            candidate.target == referenced &&
            columns.column(candidate.key) != null)
          candidate.key,
    };
    return keys.length == 1 ? keys.single : null;
  }

  static String _named(RelationKind kind, String? field) => switch (kind) {
        RelationKind.manyToOne => "@ManyToOne(field: '${field ?? '...'}')",
        RelationKind.oneToMany => "@OneToMany(mappedBy: '${field ?? '...'}')",
      };
}
