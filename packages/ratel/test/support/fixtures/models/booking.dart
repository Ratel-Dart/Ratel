import 'seat.dart';

final class Booking {
  Booking({required this.code, required this.seats});

  final String code;
  final List<Seat> seats;
}
