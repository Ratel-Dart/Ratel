import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:test/test.dart';

import '../../support/scratch_inspections.dart';
import '../../support/scratch_project.dart';

void main() {
  late ScratchProject project;
  late GenerationResult result;

  setUpAll(() async {
    project =
        await ScratchProject.create('cart', ScratchInspections.unreachable);
    result = await project.generate();
  });

  tearDownAll(() => project.dispose());

  String only(String code) => result.diagnostics
      .where((diagnostic) => diagnostic.code == code)
      .map((diagnostic) => '${diagnostic.line} ${diagnostic.message}')
      .single;

  test('reports a private class whose constraints it cannot check', () {
    expect(
      only(DiagnosticCodes.privateClass),
      startsWith('9 CartController.save -> Cart.lines uses the private type '
          '_Line.'),
    );
  });

  test('reports a constrained class nested in itself without end', () {
    expect(
      only(DiagnosticCodes.dtoUnsupportedType),
      contains('CartController.save -> Cart.chain -> Chain.next nests Chain'),
    );
  });

  test('checks the constraints of a class it only inspects', () {
    expect(
      only(DiagnosticCodes.constraintUnsupportedType),
      contains('CartController.save -> Cart.notes -> Note.text has type '
          'String, but @Min(1) checks only num'),
    );
    expect(
      only(DiagnosticCodes.constraintMisplaced),
      contains('Note._author is marked @NotBlank()'),
    );
  });

  test('says nothing about nested classes without constraints', () {
    expect(result.diagnostics, hasLength(4));
  });
}
