import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/emit/manifest_emitter.dart';
import 'package:test/test.dart';

import '../../support/generated_code.dart';
import '../../support/scratch_parameters.dart';
import '../../support/scratch_project.dart';

void main() {
  test('reads every type that a piece of text can become', () async {
    final project = await ScratchProject.create(
      'parameters',
      ScratchParameters.readable,
    );
    addTearDown(project.dispose);
    final result =
        await project.generate(write: true, entrypoint: 'bin/server.dart');
    expect(result.diagnostics, isEmpty);
    final manifest = p.join(project.output, ManifestEmitter.file);
    final problems = await GeneratedCode.problems([manifest]);
    expect(problems[manifest], isEmpty);

    const kinds = 'must be one of small, large';
    const date = 'must be an ISO-8601 date-time string';
    final missing = List.filled(12, 'null');
    final probe = await project.run('tool/probe.dart');
    expect(probe.exitCode, 0, reason: '${probe.stdout}${probe.stderr}');
    expect(jsonDecode('${probe.stdout}'), [
      [200, 'large'],
      [
        400,
        {'kind': kinds},
      ],
      [200, '2026-01-02T00:00:00.000'],
      [
        400,
        {'day': date},
      ],
      [200, missing],
      [200, missing],
      [
        200,
        [
          'small',
          '2026-01-02T03:04:05.000Z',
          '/a',
          '12345678901234567890',
          'off',
          'large',
          '3',
          '7',
          'text x',
          '2026-01-02T00:00:00.000',
          'large',
          'text p',
        ],
      ],
      [
        400,
        {
          'kind': kinds,
          'at': date,
          'link': 'must be a URI string',
          'big': 'must be an integer',
          'shown': 'must be one of on, off',
          'maybeKind': kinds,
          'maybeCount': 'must be an integer',
          'user': 'must be an integer',
          'moment': date,
          'grade': kinds,
        },
      ],
      [
        200,
        ['small', '2026-01-02T00:00:00.000'],
      ],
      [200, 'text hi'],
    ]);
  });

  test('reports a type that no piece of text can become', () async {
    final project = await ScratchProject.create(
      'refused',
      ScratchParameters.unreadable,
    );
    addTearDown(project.dispose);

    final result = await project.generate(entrypoint: 'bin/server.dart');

    const unreadable = 'cannot be read from the text of a request. Use String, '
        'int, double, num, bool, DateTime, Uri, BigInt or an enum without type '
        'parameters, or take a String and convert it in the route.';
    const private = 'is private, so the generated route table cannot name it. '
        'Make it public.';
    expect(result.hasErrors, isTrue);
    expect(
      {for (final diagnostic in result.diagnostics) diagnostic.code},
      {DiagnosticCodes.parameterUnsupportedType},
    );
    expect(
      [
        for (final diagnostic in result.diagnostics)
          (diagnostic.line, diagnostic.message),
      ],
      [
        for (final (index, (name, type, problem)) in const [
          ('id', 'Span', unreadable),
          ('tags', 'List<String>?', unreadable),
          ('filter', 'Map<String, String>?', unreadable),
          ('wait', 'Duration?', unreadable),
          ('local', '_Local?', private),
          (
            'secret',
            'Secret?',
            'stands for a private enum, so the generated route table cannot '
                'read its values. Make the enum public.',
          ),
          ('box', 'Box<int>?', unreadable),
          ('spans', 'Spans?', unreadable),
          ('pair', '(int, int)?', unreadable),
          ('type', 'ContentType?', unreadable),
          ('note', '_Note?', unreadable),
          ('code', '_Code?', private),
        ].indexed)
          (
            17 + index,
            'The parameter $name of RefusedController.show has type $type, '
                'which $problem',
          ),
      ],
    );
  });
}
