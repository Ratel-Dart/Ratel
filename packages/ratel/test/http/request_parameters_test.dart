import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:ratel/src/http/request_parameters.dart';
import 'package:test/test.dart';

import '../support/rejections.dart';

void main() {
  group('RequestParameters.coerce', () {
    Object? coerce(String? value, Type type) {
      final report = FieldReport();
      final argument = RequestParameters.coerce(value, type, report.field('x'));
      report.verify();
      return argument;
    }

    test('parses a valid integer', () {
      expect(coerce('42', int), 42);
    });

    test('parses a valid double', () {
      expect(coerce('3.5', double), 3.5);
    });

    test('parses a num and keeps an int an int', () {
      expect(coerce('3', num), allOf(isA<int>(), 3));
      expect(coerce('3.5', num), 3.5);
    });

    test('names the parameter that does not fit its type', () {
      expect(
        () => coerce('abc', int),
        Rejections.only('type', 'must be an integer', field: 'x'),
      );
      for (final type in [double, num]) {
        for (final value in ['abc', 'NaN', 'Infinity']) {
          expect(
            () => coerce(value, type),
            Rejections.only('type', 'must be a number', field: 'x'),
            reason: '$type $value',
          );
        }
      }
      for (final value in ['banana', '1', 'yes']) {
        expect(
          () => coerce(value, bool),
          Rejections.only('type', 'must be a boolean', field: 'x'),
          reason: value,
        );
      }
    });

    test('parses bool true/false case-insensitively', () {
      expect(coerce('true', bool), isTrue);
      expect(coerce('FALSE', bool), isFalse);
      expect(coerce('on', bool), isTrue);
    });

    test('parses a date-time, a URI and a BigInt', () {
      expect(coerce('2026-01-02', DateTime), DateTime(2026, 1, 2));
      expect(
        coerce('2026-01-02T03:04:05Z', DateTime),
        DateTime.utc(2026, 1, 2, 3, 4, 5),
      );
      expect(coerce('/a?b=c', Uri), Uri.parse('/a?b=c'));
      expect(
        coerce('12345678901234567890', BigInt),
        BigInt.parse('12345678901234567890'),
      );
      for (final (value, type, message) in [
        ('today', DateTime, 'must be an ISO-8601 date-time string'),
        ('http://[', Uri, 'must be a URI string'),
        ('1.5', BigInt, 'must be an integer'),
      ]) {
        expect(
          () => coerce(value, type),
          Rejections.only('type', message, field: 'x'),
          reason: '$type $value',
        );
      }
    });

    test('reads a blank value as a missing one unless it is a string', () {
      for (final type in [int, double, num, bool, DateTime, BigInt]) {
        expect(coerce('', type), isNull, reason: '$type');
      }
      expect(coerce('', String), '');
    });

    test('passes strings through unchanged', () {
      expect(coerce('hello', String), 'hello');
      expect(coerce(null, String), isNull);
    });
  });

  group('RequestParameters.queryValue', () {
    test('returns the decoded value of a query parameter', () {
      expect(
        RequestParameters.queryValue(Uri.parse('/s?q=a%20b'), 'q'),
        'a b',
      );
    });

    test('rejects a percent-escape that is not UTF-8', () {
      expect(
        () => RequestParameters.queryValue(Uri.parse('/s?q=%FF'), 'q'),
        throwsA(isA<BadRequestException>()
            .having((e) => e.message, 'message', 'Malformed query string')),
      );
    });
  });
}
