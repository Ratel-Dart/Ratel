import 'package:ratel/ratel.dart';

import '../models/booking.dart';

final class BookingController {
  Future<Response> search(
    int? limit,
    double? price,
    String? team,
    String? session,
  ) async =>
      Response.json(data: {
        'limit': limit,
        'price': price,
        'team': team,
        'session': session,
      });

  Future<Response> book(int id, Booking booking) async => Response.json(
        data: {'id': id, 'code': booking.code, 'seats': booking.seats.length},
      );

  Future<Response> reject() async => throw const ValidationException([
        FieldError(field: 'code', rule: 'unique', message: 'is already taken'),
      ]);
}
