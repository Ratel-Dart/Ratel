import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';

import '../constraints/uppercase.dart';
import '../controllers/booking_controller.dart';
import '../models/booking.dart';

abstract final class BookingControllerDefinition {
  static const value = ControllerDefinition<BookingController>(
    create: BookingController.new,
    routes: [
      RouteDefinition<BookingController>(
        method: 'GET',
        path: '/bookings',
        parameters: [
          RouteParameter(
            name: 'limit',
            location: ParameterLocation.query,
            type: int,
            constraints: [Min(1), Max(100)],
          ),
          RouteParameter(
            name: 'price',
            location: ParameterLocation.query,
            type: double,
            constraints: [Min(0.5)],
          ),
          RouteParameter(
            name: 'X-Team',
            location: ParameterLocation.header,
            type: String,
            constraints: [Uppercase(message: 'must shout')],
          ),
          RouteParameter(
            name: 'session',
            location: ParameterLocation.cookie,
            type: String,
            constraints: [Size(min: 4)],
          ),
        ],
        invoke: _search,
      ),
      RouteDefinition<BookingController>(
        method: 'PUT',
        path: '/bookings/:id',
        parameters: [
          RouteParameter(
            name: 'id',
            location: ParameterLocation.path,
            type: int,
            isRequired: true,
            constraints: [Min(1)],
          ),
          RouteParameter(
            name: 'booking',
            location: ParameterLocation.body,
            type: Booking,
            isRequired: true,
          ),
        ],
        invoke: _book,
      ),
      RouteDefinition<BookingController>(
        method: 'POST',
        path: '/bookings/taken',
        invoke: _reject,
      ),
    ],
  );

  static Object? _search(
    BookingController controller,
    List<Object?> arguments,
  ) =>
      controller.search(
        arguments[0] as int?,
        arguments[1] as double?,
        arguments[2] as String?,
        arguments[3] as String?,
      );

  static Object? _book(BookingController controller, List<Object?> arguments) =>
      controller.book(arguments[0] as int, arguments[1] as Booking);

  static Object? _reject(
    BookingController controller,
    List<Object?> arguments,
  ) =>
      controller.reject();
}
