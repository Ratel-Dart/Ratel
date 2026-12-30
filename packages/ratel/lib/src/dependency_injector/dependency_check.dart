import '../runtime/instance_provider.dart';
import 'dependency_messages.dart';
import 'injected_type.dart';
import 'injection_container.dart';

final class DependencyCheck {
  DependencyCheck._(this._container);

  final InjectionContainer _container;
  final Set<InjectedType<Object?>> _checked = {};
  final Map<(InjectedType<Object?> type, InjectedType<Object?>? valueOwner),
      List<List<InjectedType<Object?>>>> _missing = {};
  final List<String> _problems = [];

  static void verify(
    InjectionContainer container,
    Iterable<InjectedType<Object?>> controllers,
  ) {
    final check = DependencyCheck._(container);
    controllers.forEach(check._controller);
    final problems = [
      for (final MapEntry(key: (type, _), value: paths)
          in check._missing.entries)
        DependencyMessages.missing(paths, type, container.obstacleOf(type)),
      ...check._problems,
    ];
    if (problems.isNotEmpty) throw StateError(problems.join('\n'));
  }

  void _controller(InjectedType<Object?> type) {
    final registered = _container.registeredAs(type);
    if (registered != null) {
      if (registered.type.isNullable) {
        _problems.add(DependencyMessages.mayBeNull(const [], type, registered));
      }
      return;
    }
    final provider = _container.available(type);
    if (provider == null) {
      _missing.putIfAbsent((type, null), () => []);
    } else if (_checked.add(type)) {
      _follow(provider, [type]);
    }
  }

  void _follow(
    InstanceProvider<Object> provider,
    List<InjectedType<Object?>> path,
  ) {
    for (final dependency in provider.dependencies) {
      final type = dependency.type;
      final (registered, next) =
          _container.find(dependency, owner: provider.type);
      final refusal = DependencyMessages.refusal(path, dependency, registered);
      if (refusal != null) {
        _problems.add(refusal);
      } else if (next == null) {
        final isMissing = registered.isEmpty &&
            dependency.defaultValue == null &&
            !type.isNullable;
        if (isMissing) _paths(type, path.last).add(path);
      } else if (path.contains(next.type)) {
        _problems.add(DependencyMessages.loop([...path, next.type]));
      } else if (_checked.add(next.type)) {
        _follow(next, [...path, next.type]);
      }
    }
  }

  List<List<InjectedType<Object?>>> _paths(
    InjectedType<Object?> type,
    InjectedType<Object?> owner,
  ) =>
      _missing.putIfAbsent(
        (type, DependencyMessages.isValue(type) ? owner : null),
        () => [],
      );
}
