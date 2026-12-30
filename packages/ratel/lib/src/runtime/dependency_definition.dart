import '../dependency_injector/injected_type.dart';

final class DependencyDefinition<T> {
  const DependencyDefinition({this.defaultValue, bool isOptional = false})
      : isOptional = isOptional || defaultValue != null;

  final T? defaultValue;
  final bool isOptional;

  InjectedType<T> get type => InjectedType<T>();
}
