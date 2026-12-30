import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'relation_kind.dart';

final class ScannedRelation {
  const ScannedRelation({
    required this.field,
    required this.type,
    required this.kind,
    required this.element,
    required this.target,
    required this.key,
  });

  final String field;
  final DartType type;
  final RelationKind kind;
  final FieldElement element;
  final InterfaceElement target;
  final String key;
}
