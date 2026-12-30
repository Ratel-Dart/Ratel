import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  const errors = [
    FieldError(field: 'name', rule: 'notBlank', message: 'must not be blank'),
    FieldError(field: 'id', rule: 'required', message: 'is required'),
  ];

  test('is a 400 with a summary of its own', () {
    const exception = ValidationException(errors);
    expect(exception, isA<BadRequestException>());
    expect(exception.statusCode, 400);
    expect(exception.message, 'Request validation failed');
    expect(exception.errors, errors);
  });

  test('takes another summary and headers', () {
    const exception =
        ValidationException(errors, 'Try again', {'Retry-After': '1'});
    expect(exception.message, 'Try again');
    expect(exception.headers, {'Retry-After': '1'});
  });

  test('prints every error', () {
    expect(
      '${const ValidationException(errors)}',
      'ValidationException: name must not be blank, id is required',
    );
  });
}
