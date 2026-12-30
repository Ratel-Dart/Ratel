import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:test/test.dart';

import '../../support/scratch_project.dart';

void main() {
  test('refuses a condition that Dart ignores in an import or export',
      () async {
    final project = await ScratchProject.create('conditions', const {
      'lib/info_stub.dart': '''
class Info {}
''',
      'lib/info_real.dart': '''
class Info {}
''',
      'lib/info.dart': '''
export 'info_stub.dart'
    if (dart.library.io) 'info_real.dart'
    if (dart.vm.product) 'info_stub.dart';
''',
      'lib/service.dart': '''
import 'info_stub.dart' if (dart.vm.product == 'true') 'info_real.dart';

class Service {
  final info = Info();
}
''',
      'bin/server.dart': '''
import 'package:conditions/info.dart';

void main() => Info();
''',
    });
    addTearDown(project.dispose);

    final result = await project.generate(entrypoint: 'bin/server.dart');

    final conditions = [
      for (final diagnostic in result.diagnostics)
        if (diagnostic.code == DiagnosticCodes.importCondition) diagnostic,
    ];
    expect(result.hasErrors, isTrue);
    expect(
      {
        for (final condition in conditions)
          p.basename(condition.path): (condition.line, condition.column),
      },
      {'info.dart': (3, 5), 'service.dart': (1, 25)},
    );
    expect(
      conditions.first.message,
      'Dart never applies this condition: an import or export can only depend '
      'on dart.library.* variables, not on dart.vm.product. Remove it, and '
      "read const bool.fromEnvironment('dart.vm.product') in the code instead.",
    );
  });
}
