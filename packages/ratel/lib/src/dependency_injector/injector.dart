import '../runtime/dependency_definition.dart';
import 'injected_type.dart';
import 'injection_container.dart';

class Injector {
  static Injector ambient = Injector.scoped();

  Injector.scoped() : this.over(InjectionContainer());

  Injector.over(this.container) {
    container.injector = this;
  }

  factory Injector() => InjectionContainer.building ?? ambient;

  InjectionContainer container;

  void put<T>(T Function() factory) =>
      container.put(InjectedType<T>(), factory);

  bool contains<T>() => container.contains(DependencyDefinition<T>());

  T get<T>() => container.resolve(DependencyDefinition<T>()) as T;

  void clear() => container.clear();
}
