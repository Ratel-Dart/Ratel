import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../model/relation_kind.dart';
import '../model/scanned_relation.dart';
import 'column_types.dart';
import 'constant_values.dart';
import 'entity_advice.dart';
import 'orm_annotations.dart';

final class RelationScanner {
  RelationScanner({
    required List<LibraryElement> libraries,
    required List<ClassElement> entities,
    required void Function(Element element, String code, String message) report,
  })  : _project = libraries.toSet(),
        _entities = entities.toSet(),
        _report = report;

  final Set<LibraryElement> _project;
  final Set<InterfaceElement> _entities;
  final void Function(Element element, String code, String message) _report;
  late final bool _ormHasRelations = _project.any(_importsRelations);

  static final _leadingCapitals = RegExp('^(?:[A-Z]+(?![a-z])|[A-Z])');

  static bool isRelation(FieldElement field) =>
      OrmAnnotations.present(field, OrmAnnotations.relations).isNotEmpty;

  ScannedRelation? scan(
    FieldElement field,
    DartType type, {
    required String entity,
  }) {
    final name = field.name ?? '';
    final label = '$entity.$name';
    final marks = OrmAnnotations.present(field, OrmAnnotations.relations);
    final mark = marks.first;
    if (_conflicts(field, label, marks)) return null;
    if (field.isPrivate) {
      _report(
        field,
        DiagnosticCodes.entityPrivateField,
        '$label is marked @$mark(), but it is private, so it cannot be a '
        'relation: the generated entity mapper lives in another library. Make '
        'it public, or remove @$mark().',
      );
      return null;
    }
    if (ColumnTypes.isUnresolved(type)) return null;
    final kind = mark == OrmAnnotations.manyToOne
        ? RelationKind.manyToOne
        : RelationKind.oneToMany;
    final problem = switch (kind) {
      RelationKind.manyToOne => _singleProblem(type),
      RelationKind.oneToMany => _listProblem(type),
    };
    if (problem != null) {
      _report(
        field,
        DiagnosticCodes.entityRelationType,
        '$label has type ${type.getDisplayString()}, $problem.',
      );
      return null;
    }
    final (:parameter, :fallback) = switch (kind) {
      RelationKind.manyToOne => (parameter: 'field', fallback: '${name}Id'),
      RelationKind.oneToMany => (
          parameter: 'mappedBy',
          fallback: '${_lowerCamel(entity)}Id',
        ),
    };
    final key = ConstantValues.string(
          OrmAnnotations.first(field, mark),
          parameter,
        ) ??
        fallback;
    if (key.isEmpty) {
      _report(
        field,
        DiagnosticCodes.entityRelationKey,
        "$label sets an empty foreign key with @$mark($parameter: ''). Name "
        'the field that holds the key, or remove $parameter: to use '
        '"$fallback".',
      );
      return null;
    }
    return ScannedRelation(
      field: name,
      type: type,
      kind: kind,
      element: field,
      target: (_entityIn(type) ?? _entityInList(type))!,
      key: key,
    );
  }

  String? suggestion(DartType type) {
    if (!_ormHasRelations) return null;
    final single = _entityIn(type);
    if (single != null) {
      final declared = ColumnTypes.isNullable(type)
          ? ''
          : ' and declare it as ${_name(single)}?';
      return '${_name(single)} is an @Entity, so mark the field '
          '@ManyToOne()$declared to make it a relation';
    }
    final many = _entityInList(type);
    if (many == null) return null;
    return '${_name(many)} is an @Entity, so mark the field @OneToMany() to '
        'make it a relation';
  }

  bool _conflicts(FieldElement field, String label, List<String> marks) {
    final others = OrmAnnotations.present(field, const [
      OrmAnnotations.id,
      OrmAnnotations.column,
      OrmAnnotations.transient,
    ]);
    if (marks.length == 1 && others.isEmpty) return false;
    final listed =
        [...marks, ...others].map((name) => '@$name()').join(' and ');
    final reason = others.isEmpty
        ? '@ManyToOne() holds one entity and @OneToMany() a List of them'
        : 'a relation is not a column: its foreign key is a field of its own';
    _report(
      field,
      DiagnosticCodes.ormAnnotationMisplaced,
      '$label is marked $listed, but $reason. Keep only one of them.',
    );
    return true;
  }

  String? _singleProblem(DartType type) {
    final many = _entityInList(type);
    if (many != null) {
      return 'but @ManyToOne() points at one entity. Mark it @OneToMany() '
          'instead, or declare it as ${_name(many)}?';
    }
    final single = _entityIn(type);
    if (single == null) return _notEntity(type, OrmAnnotations.manyToOne);
    if (ColumnTypes.isNullable(type)) return null;
    return 'but a relation is null until a query includes it. Declare it as '
        '${_name(single)}?';
  }

  String? _listProblem(DartType type) {
    final single = _entityIn(type);
    if (single != null) {
      return 'but @OneToMany() loads a List of entities. Mark it @ManyToOne() '
          'instead, or declare it as List<${_name(single)}>?';
    }
    if (type is! InterfaceType || type.typeArguments.length != 1) {
      return 'but @OneToMany() loads a List of entities. Declare it as a List '
          'of an @Entity class, or remove @OneToMany()';
    }
    final element = type.typeArguments.first;
    final many = _entityIn(element);
    if (many == null) return _notEntity(element, OrmAnnotations.oneToMany);
    if (type.isDartCoreList && !ColumnTypes.isNullable(element)) return null;
    return 'but @OneToMany() loads a List of entities. Declare it as '
        'List<${_name(many)}>?';
  }

  String _notEntity(DartType type, String mark) {
    final display = type.element?.displayName ?? type.getDisplayString();
    final element = type.element;
    if (element is! InterfaceElement) {
      return 'and $display is not an @Entity. Point it at an @Entity class, or '
          'remove @$mark()';
    }
    if (OrmAnnotations.has(element, OrmAnnotations.entity)) {
      return 'and $display is an @Entity declared outside this project. '
          '${EntityAdvice.move(element)}';
    }
    final advice = EntityAdvice.annotate(element, _project) ??
        'Point it at a concrete @Entity class of this project';
    return 'and $display is not an @Entity. $advice, or remove @$mark()';
  }

  InterfaceElement? _entityIn(DartType type) {
    final element = type is InterfaceType ? type.element : null;
    return _entities.contains(element) ? element : null;
  }

  InterfaceElement? _entityInList(DartType type) =>
      type is InterfaceType && type.isDartCoreList
          ? _entityIn(type.typeArguments.first)
          : null;

  static bool _importsRelations(LibraryElement library) =>
      library.fragments.any(
        (fragment) => fragment.importedLibraries.any(
          (imported) => OrmAnnotations.relations
              .every((name) => OrmAnnotations.exports(imported, name)),
        ),
      );

  static String _name(InterfaceElement element) => element.name ?? '';

  static String _lowerCamel(String name) => name.replaceFirstMapped(
        _leadingCapitals,
        (match) => match[0]!.toLowerCase(),
      );
}
