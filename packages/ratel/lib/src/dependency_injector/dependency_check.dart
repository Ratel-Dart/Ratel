import '../runtime/instance_provider.dart';
import 'dependency_messages.dart';
import 'injected_type.dart';
import 'injection_scope.dart';

final class DependencyCheck {
  DependencyCheck._(this._scope);

  final InjectionScope _scope;
  final Set<InjectedType<Object?>> _checked = {};
  final Map<(InjectedType<Object?> type, InjectedType<Object?>? valueOwner),
      List<List<InjectedType<Object?>>>> _missing = {};
  final List<String> _problems = [];

  static void verify(
    InjectionScope scope,
    Iterable<InjectedType<Object?>> controllers,
  ) {
    final check = DependencyCheck._(scope);
    controllers.forEach(check._controller);
    final problems = [
      for (final MapEntry(key: (type, _), value: paths)
          in check._missing.entries)
        DependencyMessages.missing(paths, type, scope.obstacleOf(type)),
      ...check._problems,
    ];
    if (problems.isNotEmpty) throw StateError(problems.join('\n'));
  }

  void _controller(InjectedType<Object?> type) {
    final registered = _scope.registeredAs(type);
    if (registered != null) {
      if (registered.type.isNullable) {
        _problems.add(DependencyMessages.mayBeNull(const [], type, registered));
      }
      return;
    }
    final provider = _scope.available(type);
    if (provider == null) {
      _missing.putIfAbsent((type, null), () => []);
    } else if (_checked.add(type)) {
      _follow(provider, [type]);
    }
  }

  void _follow(
    InstanceProvider<Object?> provider,
    List<InjectedType<Object?>> path,
  ) {
    for (final dependency in provider.dependencies) {
      final type = dependency.type;
      final found = _scope.find(dependency, owner: provider.type);
      final refusal = DependencyMessages.refusal(path, dependency, found);
      if (refusal != null) {
        _problems.add(refusal);
      } else if (found.isEmpty) {
        final isMissing = dependency.defaultValue == null && !type.isNullable;
        if (isMissing) _paths(type, path.last).add(path);
      } else if (path.contains(found.single.type)) {
        _problems.add(DependencyMessages.loop([...path, found.single.type]));
      } else if (_checked.add(found.single.type)) {
        _follow(found.single, [...path, found.single.type]);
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
