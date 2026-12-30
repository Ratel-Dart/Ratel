import '../dependency_injector/injected_type.dart';
import 'dependency_definition.dart';

abstract interface class InstanceProvider<T extends Object> {
  InjectedType<T> get type;

  String? get obstacle;

  List<DependencyDefinition<Object?>> get dependencies;

  T build(List<Object?> arguments);
}
