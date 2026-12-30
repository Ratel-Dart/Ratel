import '../runtime/dependency_definition.dart';
import '../runtime/instance_provider.dart';
import 'injected_type.dart';

final class Registration implements InstanceProvider<Object?> {
  Registration(this.type, this._create) : order = _created++;

  Registration.again(Registration other)
      : type = other.type,
        order = other.order,
        _create = other._create;

  static int _created = 0;

  @override
  final InjectedType<Object?> type;

  final int order;
  final Object? Function() _create;

  @override
  String? get obstacle => null;

  @override
  List<DependencyDefinition<Object?>> get dependencies => const [];

  @override
  Object? build(List<Object?> arguments) => _create();
}
