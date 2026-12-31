import 'package:analyzer/dart/element/element.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../diagnostics/element_diagnostics.dart';
import '../diagnostics/ratel_diagnostic.dart';
import '../model/parameter_source.dart';
import '../model/scanned_parameter.dart';
import '../model/scanned_route.dart';
import 'constraint_checks.dart';
import 'parameter_types.dart';

abstract final class RouteParameterChecks {
  static void check(
    ClassElement controller,
    List<ScannedRoute> routes,
    List<RatelDiagnostic> diagnostics,
  ) {
    if (routes.isEmpty) return;
    final owner = '${controller.name}.${routes.first.methodName}';
    checkConstraints(controller, owner, routes.first.parameters, diagnostics);
    for (final parameter in routes.first.parameters) {
      final problem = ParameterTypes.problem(parameter, controller.library);
      if (problem != null) {
        diagnostics.add(ElementDiagnostics.at(
          parameter.element,
          DiagnosticCodes.parameterUnsupportedType,
          'The parameter ${parameter.dartName} of $owner has type '
          '${parameter.type.getDisplayString()}, which $problem.',
        ));
      }
      if (parameter.source != ParameterSource.unbound) continue;
      diagnostics.add(ElementDiagnostics.at(
        parameter.element,
        DiagnosticCodes.unboundParameter,
        'The parameter ${parameter.dartName} of $owner has no binding '
        'annotation, so Ratel has no request value to pass to it. Annotate '
        "it with @PathParam('name'), @Param(), @Header('name'), "
        "@CookieParam('name') or @Body(), or type it as RequestContext or "
        'MultipartData.',
      ));
    }
    for (final route in routes) {
      final segments = [
        for (final segment in route.path.split('/'))
          if (segment.startsWith(':')) segment.substring(1),
      ];
      for (final parameter in route.parameters) {
        if (parameter.source != ParameterSource.path) continue;
        final name = parameter.bindingName;
        if (segments.contains(name)) continue;
        final known = segments.isEmpty
            ? 'The path declares no :name segments'
            : 'The path declares ${segments.map((s) => ':$s').join(', ')}';
        diagnostics.add(ElementDiagnostics.at(
          parameter.element,
          DiagnosticCodes.unknownPathParam,
          "The @PathParam('$name') on the parameter ${parameter.dartName} of "
          '$owner names no :$name segment of ${route.verb} ${route.path}. '
          '$known; rename the @PathParam or add :$name to the route path.',
        ));
      }
    }
  }

  static void checkConstraints(
    ClassElement controller,
    String owner,
    List<ScannedParameter> parameters,
    List<RatelDiagnostic> diagnostics,
  ) {
    for (final parameter in parameters) {
      final subject = 'The parameter ${parameter.dartName} of $owner';
      for (final constraint in parameter.constraints) {
        final problem = switch (parameter.source) {
          ParameterSource.unbound => null,
          ParameterSource.path ||
          ParameterSource.query ||
          ParameterSource.header ||
          ParameterSource.cookie =>
            ConstraintChecks.problem(
              constraint,
              subject,
              parameter.type,
              controller.library.typeSystem,
            ),
          _ => (
              code: DiagnosticCodes.constraintMisplaced,
              message: '$subject is marked ${constraint.source}, but Ratel '
                  'checks constraints only on @PathParam, @Param, @Header and '
                  '@CookieParam parameters and on the fields of a @Body() '
                  'class. Move it to one of those, or remove it.',
            ),
        };
        if (problem == null) continue;
        diagnostics.add(ElementDiagnostics.at(
          parameter.element,
          problem.code,
          problem.message,
        ));
      }
    }
  }
}
