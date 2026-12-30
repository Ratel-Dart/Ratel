final class InjectedType<T> {
  InjectedType();

  final Type _key = _typeOf<T?>();

  bool get isNullable => null is T;

  bool accepts(InjectedType<Object?> other) =>
      other == this || other is InjectedType<T?> && !_acceptsAnyObject;

  bool get _acceptsAnyObject => const <Object>[] is List<T>;

  static Type _typeOf<X>() => X;

  @override
  bool operator ==(Object other) => other is InjectedType && other._key == _key;

  @override
  int get hashCode => _key.hashCode;

  @override
  String toString() {
    final name = '$T';
    return isNullable && name.endsWith('?')
        ? name.substring(0, name.length - 1)
        : name;
  }
}
