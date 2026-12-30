import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../diagnostics/node_diagnostics.dart';
import '../diagnostics/ratel_diagnostic.dart';
import '../model/scanned_entity.dart';
import 'orm_annotations.dart';

final class IncludeChecks extends RecursiveAstVisitor<void> {
  IncludeChecks._(this._unit, this._entities, this._diagnostics);

  final ResolvedUnitResult _unit;
  final Map<InterfaceElement, ScannedEntity> _entities;
  final List<RatelDiagnostic> _diagnostics;

  static const _queries = {'findAll', 'findById', 'find'};
  static const _include = 'include';

  static void check(
    List<ResolvedLibraryResult> libraries,
    List<ScannedEntity> entities,
    List<RatelDiagnostic> diagnostics,
  ) {
    final scanned = <InterfaceElement, ScannedEntity>{
      for (final entity in entities) entity.element: entity,
    };
    for (final library in libraries) {
      for (final unit in library.units) {
        unit.unit.accept(IncludeChecks._(unit, scanned, diagnostics));
      }
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    if (!_queries.contains(node.methodName.name)) return;
    final entity = _queried(node);
    if (entity == null) return;
    for (final argument in node.argumentList.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != _include) {
        continue;
      }
      for (final literal in _literals(argument.argumentExpression)) {
        _path(literal, entity);
      }
    }
  }

  ScannedEntity? _queried(MethodInvocation node) {
    final method = node.methodName.element;
    if (method is! MethodElement || method.isStatic) return null;
    final owner = method.enclosingElement;
    if (owner is! InterfaceElement || owner is ExtensionTypeElement) {
      return null;
    }
    final receiver = _receiver(node);
    if (receiver == null) return null;
    final repository = OrmAnnotations.repositoryOf(receiver);
    final loads = repository
            ?.getMethod(node.methodName.name)
            ?.formalParameters
            .any((parameter) => parameter.name == _include) ??
        false;
    if (repository == null || !loads) return null;
    return _entities[repository.typeArguments.first.element];
  }

  static InterfaceType? _receiver(MethodInvocation node) {
    final target = node.realTarget;
    var type = target == null ? _enclosing(node) : target.staticType;
    while (type is TypeParameterType) {
      type = type.bound;
    }
    return type is InterfaceType ? type : null;
  }

  static DartType? _enclosing(AstNode node) {
    final declaration = node.thisOrAncestorMatching(
      (ancestor) => ancestor.parent is CompilationUnit,
    );
    return switch (declaration) {
      ClassDeclaration(:final declaredFragment?) =>
        declaredFragment.element.thisType,
      MixinDeclaration(:final declaredFragment?) =>
        declaredFragment.element.thisType,
      ExtensionTypeDeclaration(:final declaredFragment?) =>
        declaredFragment.element.thisType,
      ExtensionDeclaration(:final declaredFragment?) =>
        declaredFragment.element.extendedType,
      _ => null,
    };
  }

  static Iterable<StringLiteral> _literals(AstNode? node) => switch (node) {
        StringLiteral() => [node],
        SetOrMapLiteral(:final elements) => elements.expand(_literals),
        ListLiteral(:final elements) => elements.expand(_literals),
        ParenthesizedExpression(:final expression) => _literals(expression),
        SpreadElement(:final expression) => _literals(expression),
        ForElement(:final body) => _literals(body),
        IfElement(:final thenElement, :final elseElement) => [
            ..._literals(thenElement),
            ..._literals(elseElement),
          ],
        ConditionalExpression(:final thenExpression, :final elseExpression) => [
            ..._literals(thenExpression),
            ..._literals(elseExpression),
          ],
        _ => const [],
      };

  void _path(StringLiteral literal, ScannedEntity entity) {
    final path = literal.stringValue;
    if (path == null) return;
    ScannedEntity? current = entity;
    for (final name in path.split('.')) {
      if (current == null) return;
      final relation = current.relations
          .where((relation) => relation.field == name)
          .firstOrNull;
      if (relation == null) {
        _diagnostics.add(NodeDiagnostics.at(
          _unit,
          literal,
          DiagnosticCodes.repositoryUnknownInclude,
          'Cannot include "$path": ${current.name} has no relation "$name". '
          '${_known(current)}',
        ));
        return;
      }
      current = _entities[relation.target];
    }
  }

  static String _known(ScannedEntity entity) {
    final names = entity.relations.map((relation) => '"${relation.field}"');
    return names.isEmpty
        ? '${entity.name} has no relations: mark a field with @ManyToOne() or '
            '@OneToMany() to add one.'
        : 'The relations of ${entity.name} are ${names.join(', ')}.';
  }
}
