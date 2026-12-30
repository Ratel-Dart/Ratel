import 'built_instance.dart';
import 'injected_type.dart';
import 'injection_scope.dart';
import 'injector.dart';
import 'registration.dart';
import 'registration_table.dart';

final class InjectionContainer {
  InjectionContainer._(this._injector);

  factory InjectionContainer.of(Injector injector) =>
      _known[injector] ??= InjectionContainer._(injector);

  static final Expando<InjectionContainer> _known = Expando();

  final Injector _injector;
  List<Registration> _registrations = const [];
  final List<InjectionScope> _servers = [];

  late final InjectionScope shared = InjectionScope(_injector, this);

  void put(
    InjectedType<Object?> type,
    Object? Function() create, {
    InjectionScope? server,
  }) {
    final registrations = [
      for (final other in server?.bound ?? _registrations)
        if (other.type != type) other,
      Registration(type, create),
    ];
    if (server == null) {
      _registrations = registrations;
    } else {
      server.bound = registrations;
    }
    _refresh(_built);
  }

  void clear() {
    _registrations = const [];
    for (final server in _servers) {
      server.bound = const [];
    }
    _refresh(const {});
  }

  void attach(InjectionScope server) {
    _servers.add(server);
    _refresh(_built);
  }

  void detach(InjectionScope server) {
    final built = _built;
    if (!_servers.remove(server)) return;
    final isShared = _servers.any((other) => other.isServing);
    _refresh({
      for (final instance in built)
        if (isShared || instance.provider is Registration) instance,
    });
    server.container = InjectionContainer._(_injector)
      .._registrations = _registrations
      .._servers.add(server);
  }

  void share(BuiltInstance instance) {
    for (final scope in _scopes) {
      scope.offer(instance);
    }
  }

  List<InjectionScope> get _scopes => [shared, ..._servers];

  Set<BuiltInstance> get _built =>
      {for (final scope in _scopes) ...scope.instances};

  void _refresh(Set<BuiltInstance> built) {
    final bound = [for (final server in _servers) server.bound];
    final providers = [
      for (final server in _servers.reversed) server.providers,
    ];
    for (final scope in _scopes) {
      scope.refresh(
        RegistrationTable(
          shared: _registrations,
          bound: bound,
          server: scope == shared ? null : scope.bound,
        ),
        providers,
        built,
      );
    }
  }
}
