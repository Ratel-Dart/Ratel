import '../runtime/ratel_manifest.dart';
import 'bindings.dart';
import 'injected_type.dart';
import 'injection_container.dart';
import 'injector.dart';
import 'provider_index.dart';
import 'registration.dart';

final class ServerInjection {
  ServerInjection(this._manifest) : providers = ProviderIndex.of(_manifest);

  final RatelManifest _manifest;
  final ProviderIndex providers;
  List<Registration> _bound = const [];
  Injector? _injector;
  bool _isAttached = false;
  bool _isServing = false;

  bool get isServing => _isServing;

  void bind(Bindings? bindings) {
    final container = _attached();
    if (bindings != null) container.bind(this, bindings);
  }

  void start() {
    _attached();
    _isServing = true;
  }

  void verify() => _container.verify(
        this,
        _manifest.controllers.map((controller) => controller.type),
      );

  Object controller(InjectedType<Object?> type) =>
      _container.controller(type, this);

  void release() {
    _isServing = false;
    _detach();
  }

  InjectionContainer get _container => (_injector ?? Injector()).container;

  InjectionContainer _attached() {
    final ambient = Injector();
    if (!_isAttached || !identical(ambient, _injector)) {
      _detach();
      ambient.container
          .attach(this, _bound.map((registration) => registration.renewed()));
      _injector = ambient;
      _isAttached = true;
    }
    return ambient.container;
  }

  void _detach() {
    final injector = _injector;
    if (!_isAttached || injector == null) return;
    final used = injector.container;
    _bound = used.boundBy(this);
    injector.container = used.without(this)..injector = injector;
    _injector = Injector.over(used);
    _isAttached = false;
  }
}
