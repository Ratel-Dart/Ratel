import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/emit/manifest_emitter.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:test/test.dart';

import '../support/generated_code.dart';
import '../support/scratch_project.dart';
import '../support/scratch_requests.dart';
import '../support/scratch_services.dart';
import '../support/scratch_shapes.dart';

void main() {
  Future<(ScratchProject, GenerationResult)> generate(
    String name,
    Map<String, String> files,
  ) async {
    final project = await ScratchProject.create(
      name,
      files,
      packages: {'storage': ScratchServices.storage},
    );
    addTearDown(project.dispose);
    final result =
        await project.generate(write: true, entrypoint: 'bin/server.dart');
    expect(result.diagnostics, isEmpty);
    return (project, result);
  }

  test('writes one typed provider per class a controller reaches', () async {
    final (_, result) = await generate('users', ScratchServices.users);
    expect(result.files.first.contents, ScratchServices.usersManifest);
  });

  test('builds every shape of constructor', () async {
    final (project, _) = await generate('workshop', ScratchServices.workshop);
    final manifest = p.join(project.output, ManifestEmitter.file);
    final problems = await GeneratedCode.problems([manifest]);
    expect(problems[manifest], isEmpty);

    final probe = await project.run('tool/probe.dart');
    expect(probe.exitCode, 0, reason: '${probe.stdout}${probe.stderr}');
    expect(jsonDecode('${probe.stdout}'), {
      'before': {
        'driver': 'memory',
        'audits': 1,
        'shared': true,
        'retry': 5,
        'sender': 'noreply',
        'spare': 'null',
        'backoff': 100,
        'callback': 'null',
        'anything': 'null',
        'tag': 'null',
        'names': ['a'],
        'id': [4, 6],
        'converted': 7,
        'isEmpty': true,
        'pong': 'null',
        'bench': [100, true, 2],
        'plain': true,
        'auditor': 'null',
      },
      'after': {
        'retry': 9,
        'backoff': 100,
        'names': ['b'],
        'size': 2,
        'audits': 2,
        'auditor': true,
      },
    });
  });

  test('copies the types and defaults that generated code can repeat',
      () async {
    final (project, result) = await generate('shapes', ScratchShapes.app);
    expect(
      [for (final provider in result.app.providers) provider.name],
      [
        'ShapesController',
        'Store',
        'Parcel',
        'Client',
        'Split',
        'Mailer',
        'Visit',
        'Formats',
        'AuditLog',
      ],
    );

    final probe = await project.run('tool/probe.dart');
    expect(probe.exitCode, 0, reason: '${probe.stdout}${probe.stderr}');
    expect(jsonDecode('${probe.stdout}'), {
      'store': 'io',
      'fetched': 'here',
      'ids': ['a', 'b'],
      'order': 'id',
      'tags': ['c'],
      'count': 'null',
      'mode': 'fast',
      'parts': 8,
      'log': 'audit',
      'buffer': 'null',
      'hidden': 'null',
      'session': true,
      'converted': 3,
      'names': ['json'],
      'limits': {'a': 1},
      'kinds': ['x'],
    });
  });

  test('builds what the code asks the injector for without a controller',
      () async {
    final project =
        await ScratchProject.create('requests', ScratchRequests.app);
    addTearDown(project.dispose);
    final result =
        await project.generate(write: true, entrypoint: 'bin/server.dart');
    expect(
      result.diagnostics.map((diagnostic) => diagnostic.code),
      [DiagnosticCodes.noControllers],
    );

    final probe = await project.run('tool/probe.dart');
    expect(probe.exitCode, 0, reason: '${probe.stdout}${probe.stderr}');
    expect(
      LineSplitter.split('${probe.stdout}'),
      ['called clock', 'named clock', 'inferred clock'],
    );
  });
}
