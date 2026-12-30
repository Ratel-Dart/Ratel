import '../dependency_injector/injected_type.dart';
import 'dependency_definition.dart';
import 'instance_provider.dart';

final class ProviderDefinition<T extends Object>
    implements InstanceProvider<T> {
  const ProviderDefinition({
    required T Function(List<Object?> arguments) this.create,
    this.dependencies = const [],
  }) : obstacle = null;

  const ProviderDefinition.unavailable(String this.obstacle)
      : create = null,
        dependencies = const [];

  final T Function(List<Object?> arguments)? create;

  @override
  final List<DependencyDefinition<Object?>> dependencies;

  @override
  final String? obstacle;

  @override
  InjectedType<T> get type => InjectedType<T>();

  @override
  T build(List<Object?> arguments) => create!(arguments);
}
