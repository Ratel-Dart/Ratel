import '../runtime/dependency_definition.dart';
import '../runtime/instance_provider.dart';
import '../runtime/ratel_runtime.dart';
import 'bindings.dart';
import 'dependency_check.dart';
import 'dependency_lookup.dart';
import 'dependency_messages.dart';
import 'injected_type.dart';
import 'injector.dart';
import 'provider_index.dart';
import 'registration.dart';
import 'registration_table.dart';
import 'server_injection.dart';

final class InjectionContainer {
  InjectionContainer() : this._(const [], [], {});

  InjectionContainer._(
    Iterable<Registration> registrations,
    this._servers,
    this._provided,
  ) : _registered = RegistrationTable(registrations);

  static Injector? _building;

  static Injector? get building => _building;

  late Injector injector;

  final RegistrationTable _registered;
  final List<ServerInjection> _servers;
  final Map<InstanceProvider<Object>, Registration> _provided;
  final List<Registration> _path = [];
  ServerInjection? _serving;
  ServerInjection? _binding;

  void put(InjectedType<Object?> type, Object? Function() create) {
    if (type == InjectedType<Null>()) {
      throw ArgumentError(DependencyMessages.untyped);
    }
    _registered.add(Registration(type, create, owner: _binding));
    _dropStale();
  }

  void clear() {
    _registered.clear();
    _provided.clear();
  }

  void attach(ServerInjection server, Iterable<Registration> registrations) {
    _servers.add(server);
    _registered.addAll(registrations);
    _dropStale();
  }

  void bind(ServerInjection server, Bindings bindings) {
    _binding = server;
    try {
      bindings.dependencies();
    } finally {
      _binding = null;
    }
  }

  List<Registration> boundBy(ServerInjection server) => [
        for (final registration in _registered.all)
          if (registration.owner == server) registration,
      ];

  InjectionContainer without(ServerInjection server) {
    final others = [
      for (final other in _servers)
        if (other != server) other,
    ];
    return InjectionContainer._(
      [
        for (final registration in _registered.all)
          if (registration.owner != server) registration,
      ],
      others,
      {if (others.any((other) => other.isServing)) ..._provided},
    ).._dropStale(keepsUnbuilt: false);
  }

  bool contains(DependencyDefinition<Object?> dependency) {
    final (registered, answer) = _lookUp(dependency);
    return answer != null &&
        DependencyMessages.refusal(const [], dependency, registered) == null;
  }

  Object? resolve(
    DependencyDefinition<Object?> dependency, {
    InjectedType<Object?>? owner,
  }) {
    final (registered, answer) = _lookUp(dependency, owner: owner);
    final refusal = DependencyMessages.refusal(_types, dependency, registered);
    if (refusal != null) throw StateError(refusal);
    if (answer != null) {
      final instance = _instanceOf(answer);
      if (instance != null || dependency.type.isNullable) return instance;
    }
    if (dependency.defaultValue != null || dependency.type.isNullable) {
      return dependency.defaultValue;
    }
    throw Exception(DependencyMessages.missing(
      [if (_path.isNotEmpty) _types],
      dependency.type,
      obstacleOf(dependency.type),
    ));
  }

  Object controller(InjectedType<Object?> type, ServerInjection server) {
    final registered = _registered[type];
    final known = registered ?? _provided[server.providers[type]];
    if (known?.instance case final instance?) return instance;
    return _serve(server, () {
      final provider = registered == null ? available(type) : null;
      final registration =
          provider == null ? registered : _providedBy(provider);
      if (registration == null) {
        throw StateError(
          DependencyMessages.missing(const [], type, obstacleOf(type)),
        );
      }
      return _instanceOf(registration) ??
          (throw StateError(
            DependencyMessages.mayBeNull(const [], type, registration),
          ));
    });
  }

  void verify(
    ServerInjection server,
    Iterable<InjectedType<Object?>> controllers,
  ) =>
      _serve(server, () => DependencyCheck.verify(this, controllers));

  Registration? registeredAs(InjectedType<Object?> type) => _registered[type];

  (List<Registration>, InstanceProvider<Object>?) find(
    DependencyDefinition<Object?> dependency, {
    InjectedType<Object?>? owner,
  }) {
    final registered = _registered.fitting(dependency.type);
    if (registered.isNotEmpty || dependency.defaultValue != null) {
      return (registered, null);
    }
    final provider = available(dependency.type);
    final isLoop = provider != null &&
        owner != null &&
        dependency.type.isNullable &&
        _leadsTo(owner, provider);
    return (registered, isLoop ? null : provider);
  }

  InstanceProvider<Object>? available(InjectedType<Object?> type) => _providers
      .map((providers) => providers[type])
      .nonNulls
      .where((provider) => provider.obstacle == null)
      .firstOrNull;

  String? obstacleOf(InjectedType<Object?> type) => _providers
      .map((providers) => providers[type]?.obstacle)
      .nonNulls
      .firstOrNull;

  Iterable<ProviderIndex> get _providers => [
        if (_serving case final server?) server.providers,
        for (final server in _servers.reversed) server.providers,
        if (RatelRuntime.installed case final manifest?)
          ProviderIndex.of(manifest),
      ];

  List<InjectedType<Object?>> get _types =>
      [for (final step in _path) step.type];

  bool _leadsTo(InjectedType<Object?> owner, InstanceProvider<Object> start) {
    final seen = <InjectedType<Object?>>{};
    final pending = [start];
    while (pending.isNotEmpty) {
      final provider = pending.removeLast();
      if (provider.type == owner) return true;
      if (!seen.add(provider.type)) continue;
      pending.addAll([
        for (final dependency in provider.dependencies)
          if (find(dependency) case (_, final next?)) next,
      ]);
    }
    return false;
  }

  (List<Registration>, Registration?) _lookUp(
    DependencyDefinition<Object?> dependency, {
    InjectedType<Object?>? owner,
  }) {
    final (registered, provider) = find(dependency, owner: owner);
    final answer = provider == null
        ? (registered.length == 1 ? registered.single : null)
        : _providedBy(provider);
    _path.lastOrNull?.lookups
        .add(DependencyLookup(dependency, answer, owner: owner));
    return (registered, answer);
  }

  Registration _providedBy(InstanceProvider<Object> provider) =>
      _provided[provider] ??= Registration(
        provider.type,
        () => provider.build([
          for (final dependency in provider.dependencies)
            resolve(dependency, owner: provider.type),
        ]),
      );

  Object? _instanceOf(Registration registration) {
    if (registration.isBuilt) return registration.instance;
    if (_path.contains(registration)) {
      throw StateError(
        DependencyMessages.loop([..._types, registration.type]),
      );
    }
    final outer = _building;
    _building = injector;
    _path.add(registration);
    try {
      return registration.build();
    } finally {
      _path.removeLast();
      _building = outer;
    }
  }

  T _serve<T>(ServerInjection server, T Function() action) {
    final outer = _serving;
    _serving = server;
    try {
      return action();
    } finally {
      _serving = outer;
    }
  }

  void _dropStale({bool keepsUnbuilt = true}) {
    final known = <Registration, bool>{};
    final stale = {
      for (final registration in [..._registered.all, ..._provided.values])
        if (registration.isBuilt
            ? !_isCurrent(registration, known)
            : !keepsUnbuilt)
          registration,
    };
    _provided.removeWhere((_, registration) => stale.contains(registration));
    _registered.renew(stale);
  }

  bool _isCurrent(Registration registration, Map<Registration, bool> known) =>
      known[registration] ??= registration.lookups.every((lookup) {
        final answer = lookup.answer;
        final registered = _registered.fitting(lookup.dependency.type);
        if (registered.isEmpty && answer == null) {
          return find(lookup.dependency, owner: lookup.owner).$2 == null;
        }
        final isStillThere = registered.isEmpty
            ? _provided.containsValue(answer)
            : registered.length == 1 && identical(registered.single, answer);
        return isStillThere && _isCurrent(answer!, known);
      });
}
