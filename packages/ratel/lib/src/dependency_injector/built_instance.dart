import '../runtime/instance_provider.dart';
import 'dependency_lookup.dart';

final class BuiltInstance {
  BuiltInstance(this.provider);

  final InstanceProvider<Object?> provider;
  final List<DependencyLookup> lookups = [];
  late final Object? value;
  bool outlivesServers = false;
}
