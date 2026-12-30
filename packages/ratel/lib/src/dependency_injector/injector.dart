import '../runtime/dependency_definition.dart';
import 'injected_type.dart';
import 'injection_scope.dart';

class Injector {
  static Injector ambient = Injector.scoped();

  Injector.scoped();

  factory Injector() => InjectionScope.current?.injector ?? ambient;

  void put<T>(T Function() factory) => _scope.put(InjectedType<T>(), factory);

  bool contains<T>() => _scope.contains(DependencyDefinition<T>());

  T get<T>() => _scope.resolve(DependencyDefinition<T>()) as T;

  void clear() => _scope.clear();

  InjectionScope get _scope => InjectionScope.of(this);
}
