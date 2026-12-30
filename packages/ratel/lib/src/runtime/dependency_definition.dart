import '../dependency_injector/injected_type.dart';

final class DependencyDefinition<T> {
  const DependencyDefinition({this.defaultValue});

  final T? defaultValue;

  InjectedType<T> get type => InjectedType<T>();
}
