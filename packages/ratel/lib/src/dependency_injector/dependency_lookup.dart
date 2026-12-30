import '../runtime/dependency_definition.dart';
import 'injected_type.dart';
import 'registration.dart';

final class DependencyLookup {
  const DependencyLookup(this.dependency, this.answer, {this.owner});

  final DependencyDefinition<Object?> dependency;
  final Registration? answer;
  final InjectedType<Object?>? owner;
}
