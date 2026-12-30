import 'dart:convert';
import 'dart:io';

import 'package:ratel/ratel.dart';
import 'package:ratel/src/http/problem_details.dart';
import 'package:test/test.dart';

void main() {
  Object? body(Response response) => jsonDecode(response.toJson());

  test('describes a status and leaves out a detail that repeats it', () {
    for (final exception in [
      const NotFoundException(),
      const HttpStatusException(404, ''),
    ]) {
      final response = ProblemDetails.of(exception);
      expect(response.statusCode, 404);
      expect(response.contentType, 'application/problem+json; charset=utf-8');
      expect(body(response), {
        'type': 'about:blank',
        'title': 'Not Found',
        'status': 404,
      });
    }
  });

  test('puts a message of its own in detail', () {
    expect(body(ProblemDetails.of(const ForbiddenException('Staff only'))), {
      'type': 'about:blank',
      'title': 'Forbidden',
      'status': 403,
      'detail': 'Staff only',
    });
  });

  test('lists the errors of a ValidationException', () {
    final response = ProblemDetails.of(const ValidationException([
      FieldError(
        field: 'address.street',
        rule: 'notBlank',
        message: 'must not be blank',
      ),
    ]));
    expect(body(response), {
      'type': 'about:blank',
      'title': 'Bad Request',
      'status': 400,
      'detail': 'Request validation failed',
      'errors': [
        {
          'field': 'address.street',
          'rule': 'notBlank',
          'message': 'must not be blank',
        },
      ],
    });
  });

  test('keeps the headers of the exception but not its content type', () {
    final response = ProblemDetails.of(
      const HttpStatusException(
        503,
        'Closed for maintenance',
        headers: {'Retry-After': '60', 'Content-Type': 'text/plain'},
      ),
    );
    expect(response.headers, containsPair('Retry-After', '60'));
    expect(
      response.headers.entries.last.value,
      'application/problem+json; charset=utf-8',
    );
  });

  test('keeps what a failed response carried besides its body', () {
    final session = Cookie('session', 's1');
    final failed = Response(
      statusCode: 200,
      headers: const {
        'Access-Control-Allow-Origin': '*',
        'Content-Security-Policy': "default-src 'none'",
        'Content-Type': 'text/csv',
        'Content-Disposition': 'attachment',
        'Content-Length': '3',
        'Cache-Control': 'public',
        'ETag': '"1"',
      },
      cookies: [session],
    );
    final response = ProblemDetails.replacing(failed, 'abc-1');
    expect(response.statusCode, 500);
    expect(response.headers, {
      'Access-Control-Allow-Origin': '*',
      'Content-Security-Policy': "default-src 'none'",
      'content-type': 'application/problem+json; charset=utf-8',
    });
    expect(response.cookies, [session]);
    expect(body(response), containsPair('correlationId', 'abc-1'));
  });

  test('gives an internal error nothing but its correlation id', () {
    expect(body(ProblemDetails.internal('abc-1')), {
      'type': 'about:blank',
      'title': 'Internal Server Error',
      'status': 500,
      'correlationId': 'abc-1',
    });
  });
}
