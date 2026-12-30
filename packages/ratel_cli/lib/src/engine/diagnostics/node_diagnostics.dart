import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';

import 'ratel_diagnostic.dart';

abstract final class NodeDiagnostics {
  static RatelDiagnostic at(
    ResolvedUnitResult unit,
    AstNode node,
    String code,
    String message,
  ) {
    final location = unit.lineInfo.getLocation(node.offset);
    return RatelDiagnostic(
      code: code,
      message: message,
      path: unit.path,
      line: location.lineNumber,
      column: location.columnNumber,
    );
  }
}
