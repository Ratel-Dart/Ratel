import 'dart:async';

import '../runtime/dependency_definition.dart';
import '../runtime/instance_provider.dart';
import '../runtime/ratel_runtime.dart';
import 'bindings.dart';
import 'built_instance.dart';
import 'dependency_lookup.dart';
import 'dependency_messages.dart';
import 'injected_type.dart';
import 'injection_container.dart';
import 'injector.dart';
import 'provider_index.dart';
import 'registration.dart';

final class InjectionScope {
  InjectionScope(
    this.injector,
    this.container, {
    this.providers = const ProviderIndex.empty(),
    Iterable<Registration> bound = const [],
    WeakReference<Object>? owner,
  })  : _owner = owner,
        _registrations = {
          for (final registration in bound) registration.type: registration,
        };

  static InjectionScope? get current => _inZone(InjectionScope);

  static InjectionScope of(Injector injector) =>
      _inZone(injector) ?? InjectionContainer.of(injector).newest;

  final Injector injector;
  final InjectionContainer container;
  final ProviderIndex providers;
  final WeakReference<Object>? _owner;
  final Map<InjectedType<Object?>, Registration> _registrations;
  final Map<InstanceProvider<Object?>, BuiltInstance> _instances = {};
  final List<BuiltInstance> _path = [];
  bool isServing = false;
  bool _isBinding = false;

  late final List<InjectionScope> _own = [container.root, this];

  Iterable<Registration> get registrations => _registrations.values;

  bool get isAbandoned => !isServing && _owner != null && _owner.target == null;

  T run<T>(T Function() body) => _runIn(() => this, body);

  void bind(Bindings bindings) {
    _isBinding = true;
    try {
      run(bindings.dependencies);
    } finally {
      _isBinding = false;
    }
  }

  void put(InjectedType<Object?> type, Object? Function() create) {
    if (type == InjectedType<Null>()) {
      throw ArgumentError(DependencyMessages.untyped);
    }
    final registrations =
        _isBinding ? _registrations : container.root._registrations;
    final replaced = registrations[type];
    registrations[type] = Registration(type, create);
    if (replaced == null) return;
    for (final scope in container.scopes) {
      scope._instances.remove(replaced);
    }
  }

  void clear() {
    for (final scope in container.scopes) {
      scope._registrations.clear();
      scope._instances.clear();
    }
  }

  void forgetServers() =>
      _instances.removeWhere((_, instance) => !instance.outlivesServers);

  bool contains(DependencyDefinition<Object?> dependency) {
    final registered = _fitting(dependency.type);
    return registered.isNotEmpty &&
        DependencyMessages.refusal(const [], dependency, registered) == null;
  }

  Object? resolve(
    DependencyDefinition<Object?> dependency, {
    InjectedType<Object?>? owner,
  }) {
    final type = dependency.type;
    final found = find(dependency, owner: owner);
    final refusal = DependencyMessages.refusal(_types, dependency, found);
    if (refusal != null) throw StateError(refusal);
    if (found.isEmpty && dependency.defaultValue == null && !type.isNullable) {
      throw Exception(DependencyMessages.missing(
        [if (_path.isNotEmpty) _types],
        type,
        obstacleOf(type),
        isAskedByHand: owner == null,
      ));
    }
    final instance = found.isEmpty ? null : _instanceOf(found.single);
    _path.lastOrNull?.lookups
        .add(DependencyLookup(dependency, instance, owner: owner));
    final isAnswered =
        instance != null && (instance.value != null || type.isNullable);
    return isAnswered ? instance.value : dependency.defaultValue;
  }

  Object controller(InjectedType<Object?> type) {
    final InstanceProvider<Object?>? provider =
        registeredAs(type) ?? available(type);
    if (provider == null) {
      throw StateError(
        DependencyMessages.missing(const [], type, obstacleOf(type)),
      );
    }
    return _instanceOf(provider).value ??
        (throw StateError(
          DependencyMessages.mayBeNull(const [], type, provider),
        ));
  }

  Registration? registeredAs(InjectedType<Object?> type) =>
      _tiers.map((tier) => _latest(tier, type)).nonNulls.firstOrNull;

  List<InstanceProvider<Object?>> find(
    DependencyDefinition<Object?> dependency, {
    InjectedType<Object?>? owner,
  }) {
    final type = dependency.type;
    if (dependency.isOptional && DependencyMessages.isValue(type)) {
      return const [];
    }
    final registered = _fitting(type);
    if (registered.isNotEmpty || dependency.isOptional) return registered;
    final provider = available(type);
    final isLoop = provider != null &&
        owner != null &&
        type.isNullable &&
        _leadsTo(owner, provider);
    return [if (provider != null && !isLoop) provider];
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
        providers,
        for (final server in container.live.reversed) server.providers,
        for (final server in container.stopped.reversed) server.providers,
        if (RatelRuntime.installed case final manifest?)
          ProviderIndex.of(manifest),
      ];

  List<List<InjectionScope>> get _tiers =>
      [_own, container.live, container.stopped];

  List<InjectedType<Object?>> get _types =>
      [for (final step in _path) step.provider.type];

  List<Registration> _fitting(InjectedType<Object?> type) {
    for (final tier in _tiers) {
      final exact = _latest(tier, type);
      if (exact != null) return [exact];
      final subtypes = {
        for (final scope in tier)
          for (final registered in scope._registrations.keys)
            if (type.accepts(registered)) registered,
      };
      if (subtypes.isNotEmpty) {
        return [for (final subtype in subtypes) _latest(tier, subtype)!];
      }
    }
    return const [];
  }

  static Registration? _latest(
    List<InjectionScope> tier,
    InjectedType<Object?> type,
  ) {
    Registration? latest;
    for (final scope in tier) {
      final registration = scope._registrations[type];
      if (registration == null) continue;
      if (latest == null || registration.order > latest.order) {
        latest = registration;
      }
    }
    return latest;
  }

  bool _leadsTo(InjectedType<Object?> owner, InstanceProvider<Object?> start) {
    final seen = <InjectedType<Object?>>{};
    final pending = [start];
    while (pending.isNotEmpty) {
      final provider = pending.removeLast();
      if (provider.type == owner) return true;
      if (!seen.add(provider.type)) continue;
      pending.addAll([
        for (final dependency in provider.dependencies) ...find(dependency),
      ]);
    }
    return false;
  }

  BuiltInstance _instanceOf(InstanceProvider<Object?> provider) =>
      _known(provider) ?? _build(provider);

  BuiltInstance? _known(InstanceProvider<Object?> provider) =>
      _instances[provider] ??
      container.scopes
          .map((scope) => scope._instances[provider])
          .nonNulls
          .where(_adopts)
          .firstOrNull;

  bool _adopts(BuiltInstance instance) {
    final provider = instance.provider;
    final own = _instances[provider];
    if (own != null) return identical(own, instance);
    final canShare = provider is Registration || container.live.contains(this);
    if (!canShare || !instance.lookups.every(_isAnswered)) return false;
    _instances[provider] = instance;
    return true;
  }

  BuiltInstance _build(InstanceProvider<Object?> provider) {
    if (_path.any((step) => step.provider == provider)) {
      throw StateError(DependencyMessages.loop([..._types, provider.type]));
    }
    final instance = BuiltInstance(provider);
    _path.add(instance);
    try {
      instance.value = _runIn(
        () => instance.outlivesServers ? container.running : this,
        () => provider.build([
          for (final dependency in provider.dependencies)
            resolve(dependency, owner: provider.type),
        ]),
      );
    } finally {
      _path.removeLast();
    }
    _instances[provider] = instance;
    instance.outlivesServers =
        container.root._registrations[provider.type] == provider &&
            instance.lookups
                .every((lookup) => lookup.answer?.outlivesServers ?? true);
    if (instance.outlivesServers) {
      container.root._instances[provider] = instance;
    }
    return instance;
  }

  bool _isAnswered(DependencyLookup lookup) {
    final found = find(lookup.dependency, owner: lookup.owner);
    final answer = lookup.answer;
    return answer == null
        ? found.isEmpty
        : found.length == 1 &&
            identical(found.single, answer.provider) &&
            _adopts(answer);
  }

  T _runIn<T>(InjectionScope Function() scope, T Function() body) =>
      runZoned(body, zoneValues: {InjectionScope: scope, injector: scope});

  static InjectionScope? _inZone(Object key) =>
      (Zone.current[key] as InjectionScope Function()?)?.call();
}
