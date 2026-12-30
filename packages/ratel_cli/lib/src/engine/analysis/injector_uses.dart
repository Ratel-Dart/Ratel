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
    final types = _typeArguments(node);
    if (method.name == 'put') {
      registered.addAll(
        types.isEmpty ? [method.library.typeProvider.neverType] : types,
      );
    } else if (method.name == 'get') {
      requested.addAll([
        for (final type in types)
          if (type is InterfaceType) JsonTypes.nonNullable(type),
      ]);
    }
  }

  static List<DartType> _typeArguments(SimpleIdentifier node) {
    final parent = node.parent;
    final holder = parent is PropertyAccess || parent is PrefixedIdentifier
        ? parent?.parent
        : parent;
    final types = holder is MethodInvocation && holder.methodName == node
        ? holder.typeArgumentTypes
        : holder is FunctionReference
            ? holder.typeArgumentTypes
            : node.tearOffTypeArgumentTypes;
    return types ?? const [];
  }

  static bool _isInjector(Element? owner) =>
      owner is InterfaceElement &&
      [owner.thisType, ...owner.allSupertypes]
          .any((type) => RatelAnnotations.isRatelType(type, 'Injector'));
}
