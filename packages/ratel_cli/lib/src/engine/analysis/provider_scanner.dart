import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../emit/constant_emitter.dart';
import '../model/scanned_controller.dart';
import '../model/scanned_dependency.dart';
import '../model/scanned_provider.dart';
import 'construction_planner.dart';
import 'json_types.dart';
import 'nameable_types.dart';

final class ProviderScanner {
  ProviderScanner._(this._isLocal);

  final bool Function(Uri library) _isLocal;
  final Set<String> _known = {};
  final List<ScannedProvider> _providers = [];

  static List<ScannedProvider> scan(
    List<ScannedController> controllers, {
    required List<InterfaceType> roots,
    required bool Function(Uri library) isLocal,
  }) {
    final scanner = ProviderScanner._(isLocal);
    for (final controller in controllers) {
      if (!controller.takesNoArguments) continue;
      scanner._known.add(JsonTypes.key(controller.element.thisType));
    }
    for (final root in roots) {
      scanner._reach(root, isRequired: true);
    }
    return scanner._providers;
  }

  void _reach(DartType type, {required bool isRequired}) {
    if (type is! InterfaceType || !NameableTypes.canName(type)) return;
    if (type.element is ExtensionTypeElement) return;
    if (!_isLocal(type.element.library.uri)) return;
    final key = JsonTypes.key(type);
    if (_known.contains(key)) return;
    final parameters =
        ConstructionPlanner.constructorOf(type)?.formalParameters ?? const [];
    final obstacle = _obstacle(type) ?? _unnameable(parameters);
    if (obstacle != null && !isRequired) return;
    _known.add(key);
    final dependencies = obstacle == null
        ? _dependencies(parameters)
        : const <ScannedDependency>[];
    _providers.add(ScannedProvider(
      type: type,
      dependencies: dependencies,
      obstacle: obstacle,
    ));
    for (final dependency in dependencies) {
      if (dependency.element.isOptional) continue;
      _reach(dependency.type, isRequired: dependency.isRequired);
    }
  }

  static String? _obstacle(InterfaceType type) => switch (type.element) {
        EnumElement() => 'it is an enum',
        MixinElement() => 'it is a mixin',
        ClassElement(isAbstract: true) ||
        ClassElement(isSealed: true) =>
          'it is abstract',
        InterfaceElement(typeParameters: [_, ...]) => 'it is generic',
        _ when ConstructionPlanner.constructorOf(type) == null =>
          'it has no public unnamed constructor',
        _ => null,
      };

  static String? _unnameable(List<FormalParameterElement> parameters) {
    for (final parameter in parameters) {
      final dependency = _dependency(parameter);
      if (dependency == null || !dependency.isRequired) continue;
      if (dependency.isInjected) continue;
      final type = dependency.type;
      final display = type.getDisplayString();
      return type is InterfaceType && type.element.isPrivate
          ? 'its constructor takes $display, which is private'
          : 'its constructor takes $display, which generated code cannot name';
    }
    return null;
  }

  static List<ScannedDependency> _dependencies(
    List<FormalParameterElement> parameters,
  ) {
    final dependencies = <ScannedDependency>[];
    var acceptsPositional = true;
    for (final parameter in parameters) {
      if (!parameter.isNamed && !acceptsPositional) continue;
      final dependency = _dependency(parameter);
      if (dependency != null) {
        dependencies.add(dependency);
      } else if (!parameter.isNamed) {
        acceptsPositional = false;
      }
    }
    return dependencies;
  }

  static ScannedDependency? _dependency(FormalParameterElement parameter) {
    final type = _normalized(parameter.type);
    final canName = NameableTypes.canName(parameter.type);
    final value = ConstructionPlanner.defaultOf(parameter);
    final isNullable =
        parameter.library?.typeSystem.isNullable(parameter.type) ??
            JsonTypes.isNullable(parameter.type);
    if (value != null && !value.isNull) {
      final canCopy = canName &&
          !NameableTypes.isErased(type) &&
          ConstantEmitter.canEmit(value);
      if (!canCopy) return null;
      return ScannedDependency(
        element: parameter,
        type: type,
        isNullable: isNullable,
        defaultValue: value,
      );
    }
    final isLeftOut = parameter.isOptional &&
        (!isNullable || _hasUnknownDefault(parameter, value));
    if (isLeftOut) return null;
    return ScannedDependency(
      element: parameter,
      type: type,
      isNullable: isNullable,
      isInjected: canName,
    );
  }

  static bool _hasUnknownDefault(
    FormalParameterElement parameter,
    DartObject? value,
  ) {
    if (value != null) return false;
    final constructor = parameter.enclosingElement;
    return ConstructionPlanner.declaresDefault(parameter) ||
        constructor is ConstructorElement &&
            constructor.redirectedConstructor != null;
  }

  static DartType _normalized(DartType type) =>
      type is InterfaceType ? JsonTypes.nonNullable(type) : type;
}
