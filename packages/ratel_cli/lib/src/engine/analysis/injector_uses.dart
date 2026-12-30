import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'json_types.dart';
import 'ratel_annotations.dart';

final class InjectorUses extends RecursiveAstVisitor<void> {
  InjectorUses._();

  final List<DartType> registered = [];
  final List<InterfaceType> requested = [];

  factory InjectorUses.scan(Iterable<CompilationUnit> units) {
    final uses = InjectorUses._();
    for (final unit in units) {
      unit.accept(uses);
    }
    return uses;
  }

  bool registers(InterfaceType type) {
    final system = type.element.library.typeSystem;
    return registered.any((candidate) => candidate is TypeParameterType
        ? system.isSubtypeOf(type, candidate.bound)
        : system.isSubtypeOf(candidate, type));
  }

  @override
  void visitComment(Comment node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final method = node.element;
    if (method is! MethodElement || !_isInjector(method.enclosingElement)) {
      return;
    }
    final parent = node.parent;
    final types = parent is MethodInvocation && parent.methodName == node
        ? parent.typeArgumentTypes
        : null;
    if (method.name == 'put') {
      registered.addAll(types ?? [method.library.typeProvider.neverType]);
    } else if (method.name == 'get') {
      requested.addAll([
        for (final type in types ?? const <DartType>[])
          if (type is InterfaceType) JsonTypes.nonNullable(type),
      ]);
    }
  }

  static bool _isInjector(Element? owner) =>
      owner is InterfaceElement &&
      [owner.thisType, ...owner.allSupertypes]
          .any((type) => RatelAnnotations.isRatelType(type, 'Injector'));
}
