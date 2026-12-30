import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';

import '../constraints/uppercase.dart';
import '../models/booking.dart';
import 'seat_codec.dart';

abstract final class BookingCodec {
  static const definition = JsonCodecDefinition<Booking>(
    encode: _encode,
    decode: _decode,
  );

  static Map<String, Object?> _encode(Booking value) => {
        'code': value.code,
        'seats': [
          for (final seat in value.seats) SeatCodec.definition.encode(seat),
        ],
      };

  static Booking? _decode(JsonFields fields) {
    final code = fields.required(
      'code',
      JsonValues.string,
      constraints: const [Uppercase(), Size(min: 2)],
    );
    final seats = fields.required(
      'seats',
      JsonValues.list(JsonValues.object(SeatCodec.definition.decode!)),
      constraints: const [Size(min: 1)],
    );
    return fields.hasErrors ? null : Booking(code: code!, seats: seats!);
  }
}
