import 'scanned_column.dart';
import 'scanned_relation.dart';

final class EntityFields {
  const EntityFields({
    required this.columns,
    required this.relations,
    required this.isValid,
  });

  final List<ScannedColumn> columns;
  final List<ScannedRelation> relations;
  final bool isValid;

  List<ScannedColumn> get ids =>
      columns.where((column) => column.isId).toList();

  ScannedColumn? column(String field) =>
      columns.where((column) => column.field == field).firstOrNull;

  ScannedRelation? relation(String field) =>
      relations.where((relation) => relation.field == field).firstOrNull;
}
