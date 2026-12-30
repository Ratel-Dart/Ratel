import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../diagnostics/element_diagnostics.dart';
import '../diagnostics/ratel_diagnostic.dart';

final class DtoReporter {
  DtoReporter(this._diagnostics);

  final List<RatelDiagnostic> _diagnostics;
  final Set<String> _reported = {};

  void report(
    Element element,
    String code,
    String message, {
    String? subject,
  }) {
    final diagnostic = ElementDiagnostics.at(_located(element), code, message);
    final identity = subject == null
        ? '$code ${diagnostic.path}:${diagnostic.line}:${diagnostic.column} '
            '$message'
        : '$code $subject';
    if (_reported.add(identity)) _diagnostics.add(diagnostic);
  }

  void privateType(
    Element anchor,
    List<String> path,
    String display,
    String? subject,
  ) {
    report(
      anchor,
      DiagnosticCodes.privateClass,
      '${path.join(' -> ')} uses the private type $display. Ratel generates '
      'JSON codecs in another library, so the type must be public: rename it '
      'without the leading underscore.',
      subject: subject,
    );
  }

  void growingType(
    InterfaceType dto,
    List<String> path,
    Element anchor,
    String subject,
  ) {
    final property = path.last;
    final trail = path.sublist(0, path.indexOf(property) + 1).join(' -> ');
    report(
      anchor,
      DiagnosticCodes.dtoUnsupportedType,
      '$trail nests ${dto.element.name} inside itself with type arguments '
      'that grow at every level, so Ratel would need JSON codecs without '
      'end. Give $property a type whose type arguments do not grow.',
      subject: subject,
    );
  }

  static Element _located(Element element) {
    final base = element.baseElement;
    if (base is FieldElement) return base.declaringFormalParameter ?? base;
    return base;
  }
}
