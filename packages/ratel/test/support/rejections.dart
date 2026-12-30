import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

abstract final class Rejections {
  static Matcher only(String rule, String message, {String field = ''}) => all([
        FieldError(field: field, rule: rule, message: message),
      ]);

  static Matcher all(List<FieldError> errors) => throwsA(
        isA<ValidationException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.errors, 'errors', errors),
      );
}
