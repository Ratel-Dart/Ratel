import 'package:ratel/runtime.dart';

import '../models/seat.dart';

abstract final class SeatCodec {
  static const definition = JsonCodecDefinition<Seat>(
    encode: _encode,
    decode: _decode,
  );

  static Map<String, Object?> _encode(Seat value) =>
      {'row': value.row, 'label': value.label};

  static Seat? _decode(JsonFields fields) {
    final row = fields.required('row', JsonValues.integer);
    final label = fields.required('label', JsonValues.string);
    return fields.hasErrors ? null : Seat(row!, label!);
  }
}
