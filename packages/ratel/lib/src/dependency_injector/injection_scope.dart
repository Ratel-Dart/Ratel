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
import 'registration_table.dart';

final class InjectionScope {
  InjectionScope(
    this.injector,
    this.container, {
    this.providers = const ProviderIndex.empty(),
    this.bound = const [],
  });

  static InjectionScope? get current =>
      Zone.current[InjectionScope] as InjectionScope?;

  static InjectionScope of(Injector injector) =>
      Zone.current[injector] as InjectionScope? ??
      InjectionContainer.of(injector).shared;

  final Injector injector;
  final ProviderIndex providers;
  final List<BuiltInstance> _path = [];
  InjectionContainer container;
  List<Registration> bound;
  bool isServing = false;
  bool _isBinding = false;
  RegistrationTable _registered = RegistrationTable();
  List<ProviderIndex> _others = const [];
  Map<InstanceProvider<Object?>, BuiltInstance> _instances = {};

  Iterable<BuiltInstance> get instances => _instances.values;

  T run<T>(T Function() body) => runZoned(
        body,
        zoneValues: {InjectionScope: this, injector: this},
      );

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
    container.put(type, create, server: _isBinding ? this : null);
  }

  void clear() => container.clear();

  void refresh(
    RegistrationTable registered,
    List<ProviderIndex> others,
    Set<BuiltInstance> built,
  ) {
    final known = {..._instances.values.where(built.contains), ...built};
    _registered = registered;
    _others = others;
    _instances = {};
    known.forEach(offer);
  }

  void offer(BuiltInstance instance) {
    if (_isCurrent(instance)) _instances[instance.provider] ??= instance;
  }

  bool contains(DependencyDefinition<Object?> dependency) {
    final found = find(dependency);
    return found.isNotEmpty &&
        DependencyMessages.refusal(const [], dependency, found) == null;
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

  Registration? registeredAs(InjectedType<Object?> type) => _registered[type];

  List<InstanceProvider<Object?>> find(
    DependencyDefinition<Object?> dependency, {
    InjectedType<Object?>? owner,
  }) {
    final registered = _registered.fitting(dependency.type);
    if (registered.isNotEmpty || dependency.defaultValue != null) {
      return registered;
    }
    final provider = available(dependency.type);
    final isLoop = provider != null &&
        owner != null &&
        dependency.type.isNullable &&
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
        ..._others,
        if (RatelRuntime.installed case final manifest?)
          ProviderIndex.of(manifest),
      ];

  List<InjectedType<Object?>> get _types =>
      [for (final step in _path) step.provider.type];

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
      _instances[provider] ?? _build(provider);

  BuiltInstance _build(InstanceProvider<Object?> provider) {
    if (_path.any((step) => step.provider == provider)) {
      throw StateError(DependencyMessages.loop([..._types, provider.type]));
    }
    final instance = BuiltInstance(provider);
    _path.add(instance);
    try {
      instance.value = run(
        () => provider.build([
          for (final dependency in provider.dependencies)
            resolve(dependency, owner: provider.type),
        ]),
      );
    } finally {
      _path.removeLast();
    }
    _instances[provider] = instance;
    container.share(instance);
    return instance;
  }

  bool _isCurrent(BuiltInstance instance) =>
      _knows(instance.provider) && instance.lookups.every(_isAnswered);

  bool _isAnswered(DependencyLookup lookup) {
    final found = find(lookup.dependency, owner: lookup.owner);
    final answer = lookup.answer;
    return answer == null
        ? found.isEmpty
        : found.length == 1 && identical(_instances[found.single], answer);
  }

  bool _knows(InstanceProvider<Object?> provider) => provider is Registration
      ? _registered.contains(provider)
      : identical(available(provider.type), provider);
}
