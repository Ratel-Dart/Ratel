import '../runtime/dependency_definition.dart';
import 'built_instance.dart';
import 'injected_type.dart';

final class DependencyLookup {
  const DependencyLookup(this.dependency, this.answer, {this.owner});

  final DependencyDefinition<Object?> dependency;
  final BuiltInstance? answer;
  final InjectedType<Object?>? owner;
}
