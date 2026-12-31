import 'dart:io';

import '../exceptions/bad_request_exception.dart';
import '../serialization/json_values.dart';
import '../validation/field_report.dart';

abstract final class RequestParameters {
  static String? cookieValue(List<Cookie> cookies, String name) {
    for (final cookie in cookies) {
      if (cookie.name == name) return cookie.value;
    }
    return null;
  }

  static String? headerValue(HttpHeaders headers, String name) =>
      headers[name]?.join(', ');

  static String? queryValue(Uri uri, String name) {
    try {
      return uri.queryParameters[name];
    } on FormatException {
      throw const BadRequestException('Malformed query string');
    }
  }

  static Object? coerce(String? value, Type targetType, FieldReport report) =>
      switch (targetType) {
        const (int) => JsonValues.integer(value, report),
        const (double) => JsonValues.real(value, report),
        const (num) => JsonValues.number(value, report),
        const (bool) => JsonValues.boolean(value, report),
        const (DateTime) => JsonValues.dateTime(value, report),
        const (Uri) => JsonValues.uri(value, report),
        const (BigInt) => JsonValues.bigInt(value, report),
        _ => value,
      };
}
