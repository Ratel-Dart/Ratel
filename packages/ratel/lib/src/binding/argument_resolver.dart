import 'dart:io';

import '../exceptions/validation_exception.dart';
import '../http/multipart_data.dart';
import '../http/multipart_parser.dart';
import '../http/request_body_reader.dart';
import '../http/request_context.dart';
import '../http/request_parameters.dart';
import '../routing/parameter_location.dart';
import '../routing/route_parameter.dart';
import '../serialization/json_codecs.dart';
import '../serialization/json_fields.dart';
import '../serialization/json_mismatch.dart';
import '../serialization/json_values.dart';
import '../validation/field_report.dart';

abstract final class ArgumentResolver {
  static Future<List<Object?>> resolve(
    List<RouteParameter> parameters,
    RequestContext ctx,
    JsonCodecs codecs,
  ) async {
    final multipart = parameters.any(
            (parameter) => parameter.location == ParameterLocation.multipart)
        ? await MultipartParser.read(
            ctx.request,
            ctx.limits.maxRequestBodyBytes,
            maxDrainBytes: ctx.limits.maxBodyDrainBytes,
          )
        : null;
    final report = FieldReport();
    final arguments = [
      for (final parameter in parameters)
        await _resolve(parameter, ctx, codecs, multipart, report),
    ];
    report.verify();
    return arguments;
  }

  static List<Object?> resolveSocket(
    List<RouteParameter> parameters,
    WebSocket socket,
    RequestContext ctx,
  ) =>
      [
        for (final parameter in parameters)
          switch (parameter.location) {
            ParameterLocation.webSocket => socket,
            ParameterLocation.context => ctx,
            _ => null,
          },
      ];

  static Future<Object?> _resolve(
    RouteParameter parameter,
    RequestContext ctx,
    JsonCodecs codecs,
    MultipartData? multipart,
    FieldReport report,
  ) async =>
      switch (parameter.location) {
        ParameterLocation.path =>
          _coerce(parameter, ctx.pathParams[parameter.name], report),
        ParameterLocation.query => _coerce(
            parameter,
            RequestParameters.queryValue(ctx.request.uri, parameter.name),
            report,
          ),
        ParameterLocation.header => _coerce(
            parameter,
            RequestParameters.headerValue(ctx.request.headers, parameter.name),
            report,
          ),
        ParameterLocation.cookie => _coerce(
            parameter,
            RequestParameters.cookieValue(ctx.request.cookies, parameter.name),
            report,
          ),
        ParameterLocation.body => _decodeBody(
            parameter,
            await _bodyJson(ctx, multipart),
            codecs,
            report,
          ),
        ParameterLocation.context => ctx,
        ParameterLocation.multipart => multipart,
        ParameterLocation.webSocket => null,
      };

  static Object? _coerce(
    RouteParameter parameter,
    String? value,
    FieldReport report,
  ) {
    final at = report.field(parameter.name);
    final start = at.mark;
    final argument = parameter.enumValues.isEmpty
        ? RequestParameters.coerce(value, parameter.type, at)
        : JsonValues.enumeration(parameter.enumValues)(value, at);
    if (at.failedSince(start)) return null;
    if (argument == null && parameter.isRequired) return at.missing();
    at.check(argument, parameter.constraints);
    return argument;
  }

  static Future<Map<String, dynamic>> _bodyJson(
    RequestContext ctx,
    MultipartData? multipart,
  ) async {
    if (multipart != null) return Map<String, dynamic>.from(multipart.fields);
    if (ctx.request.headers.contentType?.mimeType == 'multipart/form-data') {
      final form = await MultipartParser.read(
        ctx.request,
        ctx.limits.maxRequestBodyBytes,
        maxDrainBytes: ctx.limits.maxBodyDrainBytes,
      );
      return Map<String, dynamic>.from(form.fields);
    }
    final body = await RequestBodyReader.readLimited(
      ctx.request,
      ctx.limits.maxRequestBodyBytes,
      maxDrainBytes: ctx.limits.maxBodyDrainBytes,
    );
    return body.isEmpty
        ? const <String, dynamic>{}
        : RequestBodyReader.decode(ctx.request, body);
  }

  static Object? _decodeBody(
    RouteParameter parameter,
    Map<String, dynamic> json,
    JsonCodecs codecs,
    FieldReport report,
  ) {
    final decode = codecs.forType(parameter.type)?.decode;
    if (decode == null) {
      throw StateError(
        'No JSON decoder is registered for ${parameter.type}, the body of '
        'parameter "${parameter.name}".',
      );
    }
    final fields = JsonFields(json, report);
    final Object? body;
    try {
      body = decode(fields);
    } on ValidationException catch (failure) {
      if (failure.errors.isEmpty) rethrow;
      return report.include(failure);
    } catch (error) {
      if (!JsonMismatch.isCausedBy(error)) rethrow;
      return report.refusedBody(parameter.type);
    }
    if (body == null && !fields.hasErrors) {
      throw StateError(
        'The JSON decoder of ${parameter.type} returned null without '
        'reporting what is wrong.',
      );
    }
    return body;
  }
}
