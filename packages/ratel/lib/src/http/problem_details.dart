import 'dart:io';

import '../exceptions/http_status_exception.dart';
import '../exceptions/validation_exception.dart';
import '../validation/field_error.dart';
import 'reason_phrases.dart';
import 'response.dart';

abstract final class ProblemDetails {
  static const contentType = 'application/problem+json; charset=utf-8';

  static const _bodyHeaders = {
    HttpHeaders.cacheControlHeader,
    'content-disposition',
    HttpHeaders.contentEncodingHeader,
    HttpHeaders.contentLanguageHeader,
    HttpHeaders.contentLengthHeader,
    HttpHeaders.contentLocationHeader,
    HttpHeaders.contentRangeHeader,
    HttpHeaders.contentTypeHeader,
    HttpHeaders.etagHeader,
    HttpHeaders.expiresHeader,
    HttpHeaders.lastModifiedHeader,
  };

  static Response<Map<String, Object?>> of(HttpStatusException error) =>
      _response(
        error.statusCode,
        detail: error.message,
        errors: error is ValidationException ? error.errors : const [],
        headers: error.headers,
      );

  static Response<Map<String, Object?>> internal(String correlationId) =>
      _response(
        HttpStatus.internalServerError,
        correlationId: correlationId,
      );

  static Response<Map<String, Object?>> replacing(
    Response response,
    String correlationId,
  ) =>
      _response(
        HttpStatus.internalServerError,
        correlationId: correlationId,
        headers: {
          for (final MapEntry(:key, :value) in response.headers.entries)
            if (!_bodyHeaders.contains(key.toLowerCase())) key: value,
        },
        cookies: response.cookies,
      );

  static Response<Map<String, Object?>> _response(
    int statusCode, {
    String? detail,
    List<FieldError> errors = const [],
    String? correlationId,
    Map<String, String> headers = const {},
    List<Cookie> cookies = const [],
  }) {
    final title = ReasonPhrases.of(statusCode);
    final adds = detail != null && detail.isNotEmpty && detail != title;
    return Response(
      statusCode: statusCode,
      contentType: contentType,
      headers: {...headers, HttpHeaders.contentTypeHeader: contentType},
      cookies: cookies,
      data: {
        'type': 'about:blank',
        'title': title,
        'status': statusCode,
        if (adds) 'detail': detail,
        if (errors.isNotEmpty)
          'errors': [for (final error in errors) error.toJson()],
        if (correlationId != null) 'correlationId': correlationId,
      },
    );
  }
}
