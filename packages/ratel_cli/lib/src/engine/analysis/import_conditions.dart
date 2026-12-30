import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../diagnostics/node_diagnostics.dart';
import '../diagnostics/ratel_diagnostic.dart';

abstract final class ImportConditions {
  static const _variables = 'dart.vm.';

  static Iterable<RatelDiagnostic> check(ResolvedUnitResult unit) sync* {
    for (final directive in unit.unit.directives) {
      if (directive is! NamespaceDirective) continue;
      for (final configuration in directive.configurations) {
        final name = configuration.name.toSource();
        if (!name.startsWith(_variables)) continue;
        yield NodeDiagnostics.at(
          unit,
          configuration,
          DiagnosticCodes.importCondition,
          'Dart never applies this condition: an import or export can only '
          'depend on dart.library.* variables, not on $name. Remove it, and '
          "read const bool.fromEnvironment('$name') in the code instead.",
        );
      }
    }
  }
}
