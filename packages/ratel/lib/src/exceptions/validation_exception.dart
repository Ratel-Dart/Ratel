import '../validation/field_error.dart';
import 'bad_request_exception.dart';

class ValidationException extends BadRequestException {
  const ValidationException(
    this.errors, [
    super.message = 'Request validation failed',
    super.headers,
  ]);

  final List<FieldError> errors;

  @override
  String toString() => 'ValidationException: ${errors.join(', ')}';
}
