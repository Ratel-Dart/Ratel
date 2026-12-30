import 'package:analyzer/dart/element/type.dart';

import '../analysis/element_queries.dart';
import '../analysis/json_types.dart';
import '../model/json_kind.dart';
import 'import_allocator.dart';
import 'type_emitter.dart';

final class JsonExpressionEmitter {
  JsonExpressionEmitter({
    required TypeEmitter types,
    required Map<String, String> encoders,
    required Map<String, String> decoders,
  })  : _types = types,
        _encoders = encoders,
        _decoders = decoders;

  final TypeEmitter _types;
  final Map<String, String> _encoders;
  final Map<String, String> _decoders;
  int _next = 0;

  static const _values = '${ImportAllocator.runtimePrefix}.JsonValues';

  static const _readers = {
    JsonKind.integer: 'integer',
    JsonKind.real: 'real',
    JsonKind.number: 'number',
    JsonKind.string: 'string',
    JsonKind.boolean: 'boolean',
    JsonKind.dateTime: 'dateTime',
    JsonKind.uri: 'uri',
    JsonKind.bigInt: 'bigInt',
    JsonKind.opaque: 'any',
  };

  String encode(DartType type, String source) {
    if (JsonTypes.passesThrough(type)) return source;
    if (!JsonTypes.isNullable(type)) return _encodeValue(type, source);
    final value = _fresh('v');
    return 'switch ($source) { null => null, final $value => '
        '${_encodeValue(type, value)} }';
  }

  String reader(DartType type) {
    final kind = JsonTypes.kind(type);
    final scalar = _readers[kind];
    if (scalar != null) return '$_values.$scalar';
    switch (kind) {
      case JsonKind.enumeration:
        return '$_values.enumeration(${_types.nonNullable(type)}.values)';
      case JsonKind.dto:
        return '$_values.object(${_codec(_decoders, type)})';
      case JsonKind.list:
      case JsonKind.iterable:
        return _collection('list', JsonTypes.elementOf(type));
      case JsonKind.set:
        return _collection('set', JsonTypes.elementOf(type));
      case JsonKind.map:
        return _collection('map', JsonTypes.valueOf(type));
      default:
        throw StateError('No JSON decoding for ${type.getDisplayString()}.');
    }
  }

  String _collection(String method, DartType element) {
    final suffix = JsonTypes.isNullable(element) ? 'OfNullable' : '';
    return '$_values.$method$suffix(${reader(element)})';
  }

  String _encodeValue(DartType type, String source) {
    final kind = JsonTypes.kind(type);
    switch (kind) {
      case JsonKind.dateTime:
        return '$source.toIso8601String()';
      case JsonKind.uri:
      case JsonKind.bigInt:
        return '$source.toString()';
      case JsonKind.enumeration:
        return ElementQueries.declaresName(type)
            ? 'EnumName($source).name'
            : '$source.name';
      case JsonKind.dto:
        return '${_codec(_encoders, type)}($source)';
      case JsonKind.list:
      case JsonKind.set:
      case JsonKind.iterable:
        final element = _fresh('e');
        return '[for (final $element in $source) '
            '${encode(JsonTypes.elementOf(type), element)}]';
      case JsonKind.map:
        final key = _fresh('k');
        final value = _fresh('v');
        return '{for (final MapEntry(key: $key, value: $value) in '
            '$source.entries) $key: ${encode(JsonTypes.valueOf(type), value)}}';
      case JsonKind.integer:
      case JsonKind.real:
      case JsonKind.number:
      case JsonKind.string:
      case JsonKind.boolean:
      case JsonKind.opaque:
        return source;
      case JsonKind.unsupported:
        throw StateError('No JSON encoding for ${type.getDisplayString()}.');
    }
  }

  String _codec(Map<String, String> names, DartType type) {
    final key = JsonTypes.key(JsonTypes.nonNullable(type as InterfaceType));
    final name = names[key];
    if (name == null) {
      throw StateError('No codec was planned for ${type.getDisplayString()}.');
    }
    return name;
  }

  String _fresh(String prefix) => '$prefix${_next++}';
}
