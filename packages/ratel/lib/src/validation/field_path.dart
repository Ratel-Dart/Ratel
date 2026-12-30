import 'dart:convert';

final class FieldPath {
  const FieldPath.root()
      : _parent = null,
        _segment = '',
        _isKey = false,
        depth = 0;

  FieldPath.field(FieldPath parent, String name) : this._(parent, name);

  FieldPath.item(FieldPath parent, int index) : this._(parent, index);

  FieldPath.entry(FieldPath parent, String key)
      : this._(parent, key, isKey: true);

  FieldPath._(FieldPath parent, this._segment, {bool isKey = false})
      : _parent = parent,
        _isKey = isKey,
        depth = parent.depth + 1;

  static const maxLength = 256;

  static const maxDepth = 500;

  static const _cut = '…';

  final FieldPath? _parent;
  final Object _segment;
  final bool _isKey;
  final int depth;

  @override
  String toString() {
    final parts = <String>[];
    var length = 0;
    FieldPath? at = this;
    while (at != null && length <= maxLength) {
      final part = at._text;
      parts.add(part);
      length += part.length;
      at = at._parent;
    }
    final path = parts.reversed.join();
    return path.length <= maxLength ? path : '$_cut${_end(path)}';
  }

  String get _text => switch (_segment) {
        final String key when _isKey => '[${jsonEncode(_end(key))}]',
        final String name when _continues(name) => '.$name',
        final String name => name,
        final index => '[$index]',
      };

  bool _continues(String name) =>
      depth > 1 && name.isNotEmpty && !name.startsWith('[');

  static String _end(String text) =>
      text.length <= maxLength ? text : text.substring(text.length - maxLength);
}
