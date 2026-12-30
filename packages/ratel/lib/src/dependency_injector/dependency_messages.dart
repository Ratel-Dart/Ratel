import '../runtime/dependency_definition.dart';
import '../runtime/instance_provider.dart';
import 'injected_type.dart';

abstract final class DependencyMessages {
  static final Set<InjectedType<Object?>> _values = {
    InjectedType<String>(),
    InjectedType<bool>(),
    InjectedType<int>(),
    InjectedType<double>(),
    InjectedType<num>(),
    InjectedType<BigInt>(),
    InjectedType<DateTime>(),
    InjectedType<Duration>(),
    InjectedType<Uri>(),
  };

  static const untyped = 'Injector().put cannot tell which type this factory '
      'is for, because it never returns a value. Name the type: '
      'Injector().put<MyType>(() => ...).';

  static const _unseen = 'Without a registration, Ratel builds a class of your '
      'project only when a constructor it calls, or an Injector().get call in '
      'lib/ or next to the entrypoint, names that class.';

  static bool isValue(InjectedType<Object?> type) => _values.contains(type);

  static String missing(
    List<List<InjectedType<Object?>>> paths,
    InjectedType<Object?> type,
    String? obstacle, {
    bool isAskedByHand = false,
  }) {
    final chain = paths.firstOrNull ?? const [];
    final owner = chain.lastOrNull;
    final others = {for (final path in paths) path.last}..remove(owner);
    return [
      '${_unregistered(chain, type)}.',
      if (obstacle != null) 'Ratel cannot build it because $obstacle.',
      if (owner != null && isValue(type))
        'Register $owner itself in Bindings.dependencies() with '
            'Injector().put<$owner>(() => $owner(...)).'
      else
        'Register it in Bindings.dependencies() with ${_put(type)}.',
      if (others.isNotEmpty) 'Also needed by ${others.join(', ')}.',
      if (isAskedByHand && obstacle == null) _unseen,
    ].join(' ');
  }

  static String? refusal(
    List<InjectedType<Object?>> path,
    DependencyDefinition<Object?> dependency,
    List<InstanceProvider<Object?>> found,
  ) {
    final type = dependency.type;
    if (found.length > 1) {
      final candidates = found.map((other) => other.type).join(', ');
      return '${_unregistered(path, type)}, and several registered types fit '
          'it: $candidates. Choose one in Bindings.dependencies() with '
          '${_put(type)}.';
    }
    final isRefused = found.isNotEmpty &&
        found.single.type.isNullable &&
        !type.isNullable &&
        dependency.defaultValue == null;
    return isRefused ? mayBeNull(path, type, found.single) : null;
  }

  static String mayBeNull(
    List<InjectedType<Object?>> path,
    InjectedType<Object?> type,
    InstanceProvider<Object?> registered,
  ) =>
      '${_needs(path, type)} registered with a factory that may return null, '
      'because its type is ${registered.type}?. Register one that never does '
      'in Bindings.dependencies() with ${_put(type)}.';

  static String loop(List<InjectedType<Object?>> path) =>
      '${path.join(' -> ')} is a loop: none of them can be built before the '
      'others. Make one of the constructor parameters nullable, or call '
      'Injector().get() when the value is used instead of while it is built.';

  static String _unregistered(
    List<InjectedType<Object?>> path,
    InjectedType<Object?> type,
  ) =>
      '${_needs(path, type)} not registered';

  static String _needs(
    List<InjectedType<Object?>> path,
    InjectedType<Object?> type,
  ) =>
      path.isEmpty ? '$type is' : '${path.join(' -> ')} needs $type, which is';

  static String _put(InjectedType<Object?> type) => '$type'.contains('=>')
      ? 'Injector().put and that function type as its type argument'
      : 'Injector().put<$type>(() => ...)';
}
