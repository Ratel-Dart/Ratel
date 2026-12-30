import '../runtime/ratel_manifest.dart';
import 'bindings.dart';
import 'dependency_check.dart';
import 'injection_container.dart';
import 'injection_scope.dart';
import 'injector.dart';
import 'provider_index.dart';
import 'registration.dart';

final class ServerInjection {
  ServerInjection._(
    this._manifest,
    Injector injector, {
    List<Registration> bound = const [],
  }) : scope = InjectionScope(
          injector,
          InjectionContainer.of(injector),
          providers: ProviderIndex.of(_manifest),
          bound: bound,
        ) {
    scope.container.attach(scope);
  }

  factory ServerInjection.of(RatelManifest manifest, [Bindings? bindings]) {
    final injection = ServerInjection._(manifest, Injector());
    try {
      if (bindings != null) injection.scope.bind(bindings);
    } catch (_) {
      injection.release();
      rethrow;
    }
    return injection;
  }

  final RatelManifest _manifest;
  final InjectionScope scope;

  ServerInjection started() {
    final injector = Injector();
    final isAttached =
        identical(scope.container, InjectionContainer.of(injector));
    if (!isAttached) release();
    final run = isAttached
        ? this
        : ServerInjection._(
            _manifest,
            injector,
            bound: scope.bound.map(Registration.again).toList(),
          );
    run.scope.isServing = true;
    return run;
  }

  void verify() => DependencyCheck.verify(
        scope,
        _manifest.controllers.map((controller) => controller.type),
      );

  void release() {
    scope.isServing = false;
    InjectionContainer.of(scope.injector).detach(scope);
  }
}
