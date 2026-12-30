import '../serialization/json_fields.dart';

final class JsonCodecDefinition<T extends Object> {
  const JsonCodecDefinition({required this.encode, this.decode});

  final Object? Function(T value) encode;
  final T? Function(JsonFields fields)? decode;

  Type get type => T;

  Object? encodeObject(Object value) => encode(value as T);
}
