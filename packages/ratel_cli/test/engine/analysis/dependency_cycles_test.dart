import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/diagnostics/ratel_diagnostic.dart';
import 'package:test/test.dart';

import '../../support/scratch_cycles.dart';
import '../../support/scratch_project.dart';

void main() {
  Future<List<RatelDiagnostic>> diagnose(Map<String, String> extra) async {
    final project = await ScratchProject.create(
      'shop',
      {...ScratchCycles.services, ...extra},
    );
    addTearDown(project.dispose);
    final result = await project.generate(entrypoint: 'bin/server.dart');
    return result.diagnostics;
  }

  test('reports the loop where it starts and spells it out', () async {
    final cycle = (await diagnose({})).single;
    expect(cycle.code, DiagnosticCodes.dependencyCycle);
    expect(cycle.isError, isTrue);
    expect(p.basename(cycle.path), 'services.dart');
    expect((cycle.line, cycle.column), (2, 15));
    expect(
      cycle.message,
      'Ratel cannot build Orders, because its constructor leads back to it: '
      'Orders -> Invoices -> Payments -> Orders. Make one of these '
      'parameters nullable, which leaves it null, or build one of these '
      'classes yourself and register it in Bindings.dependencies(), for '
      'example with Injector().put<Orders>(() => ...).',
    );
  });

  test('reports a class that needs itself next to a longer loop', () async {
    final cycles = await diagnose(ScratchCycles.selfReference);
    expect(
      cycles.map((cycle) => cycle.message.split('. ').first),
      unorderedEquals([
        endsWith('it: Orders -> Invoices -> Payments -> Orders'),
        endsWith('it: Node -> Node'),
      ]),
    );
  });

  for (final (description, registration, members) in [
    ('names it', 'Injector().put<Payments>(() => FakePayments());', ''),
    ('infers it', 'Injector()..clear()..put(() => FakePayments());', ''),
    ('may cover it', 'register(() => FakePayments());', ScratchCycles.helper),
  ]) {
    test('accepts a loop broken by a registration that $description', () async {
      final bindings = ScratchCycles.bindings(registration, members: members);
      expect(await diagnose(bindings), isEmpty);
    });
  }

  for (final registration in [
    'final put = Injector().put; put<Payments>(FakePayments.new);',
    'final put = Injector().put<Payments>; put(FakePayments.new);',
    '(Injector().put)<Payments>(FakePayments.new);',
    'Injector().put<Payments>.call(FakePayments.new);',
    '<Payments Function()>[FakePayments.new].forEach(Injector().put);',
  ]) {
    test('accepts a loop that may be broken by $registration', () async {
      expect(await diagnose(ScratchCycles.bindings(registration)), isEmpty);
    });
  }

  test('accepts a registration in a file the analyzer excludes', () async {
    expect(
      await diagnose({
        ...ScratchCycles.bindings(
          'Injector().put<Payments>(() => FakePayments());',
        ),
        'analysis_options.yaml':
            'analyzer:\n  exclude:\n    - lib/bindings.dart\n',
      }),
      isEmpty,
    );
  });

  test('reports a loop that only a factory asks for', () async {
    final diagnostics = await diagnose(ScratchCycles.bindings(
      'Injector()..put<Payments>(() => FakePayments())'
      '..put<Object>(() => Injector().get<Node>());',
    ));
    expect(
      diagnostics.single.message,
      startsWith(
        'Ratel cannot build Node, because its constructor leads back to it: '
        'Node -> Node.',
      ),
    );
  });

  test('ignores a loop that Ratel never has to build', () async {
    expect(
      await diagnose({
        ...ScratchCycles.unusedLoop,
        ...ScratchCycles.optionalReference,
        ...ScratchCycles.bindings(
          'Injector()..put<Payments>(() => FakePayments())'
          '..put<Tree>(() => Tree.empty());',
        ),
      }),
      isEmpty,
    );
  });

  test('accepts a loop broken by a registration outside lib', () async {
    final diagnostics = await diagnose({
      'test/fakes.dart': '''
import 'package:ratel/ratel.dart';
import 'package:shop/services.dart';

void main() => Injector().put<Payments>(() => FakePayments());
''',
    });
    expect(diagnostics, isEmpty);
  });

  test('still reports a loop when something unrelated is registered', () async {
    for (final registration in [
      'Injector().put<Archive>(() => throw UnimplementedError());',
      'Injector().get<Payments>();',
      'Shelf().put<Payments>(() => FakePayments());',
    ]) {
      final diagnostics = await diagnose(ScratchCycles.bindings(registration));
      expect(
        diagnostics.where(
          (diagnostic) => diagnostic.code == DiagnosticCodes.dependencyCycle,
        ),
        hasLength(1),
        reason: registration,
      );
    }
  });
}
