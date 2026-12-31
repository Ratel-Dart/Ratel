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
    Iterable<Registration> bound = const [],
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
      injection.scope.container.detach(injection.scope);
      rethrow;
    }
    return injection;
  }

  final RatelManifest _manifest;
  final InjectionScope scope;

  ServerInjection started() {
    final injector = Injector();
    final container = scope.container;
    final isReady =
        identical(scope.injector, injector) && container.live.contains(scope);
    if (!isReady) container.detach(scope);
    final run = isReady
        ? this
        : ServerInjection._(
            _manifest,
            injector,
            bound: scope.registrations.map(Registration.again),
          );
    run.scope.isServing = true;
    run.scope.container.attach(run.scope);
    return run;
  }

  void verify() => DependencyCheck.verify(
        scope,
        _manifest.controllers.map((controller) => controller.type),
      );

  void release() => scope.container.retire(scope);
}
