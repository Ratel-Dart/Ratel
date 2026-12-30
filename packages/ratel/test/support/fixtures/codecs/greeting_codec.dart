import 'package:ratel/runtime.dart';

import '../models/greeting.dart';

abstract final class GreetingCodec {
  static const definition = JsonCodecDefinition<Greeting>(
    encode: _encode,
    decode: _decode,
  );

  static Map<String, Object?> _encode(Greeting value) =>
      {'message': value.message};

  static Greeting _decode(JsonFields fields) =>
      Greeting(message: fields.json['message'] as String? ?? '');
}
