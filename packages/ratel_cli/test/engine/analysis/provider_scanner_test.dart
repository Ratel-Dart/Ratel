import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/emit/manifest_emitter.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:ratel_cli/src/process/dart_sdk.dart';
import 'package:test/test.dart';

import '../../support/generated_code.dart';
import '../../support/scratch_obstacles.dart';
import '../../support/scratch_project.dart';

void main() {
  late ScratchProject project;
  late GenerationResult result;

  setUpAll(() async {
    project = await ScratchProject.create(
      'obstacles',
      ScratchObstacles.app,
      packages: {'remote': ScratchObstacles.remote},
    );
    result = await project.generate(write: true, entrypoint: 'bin/server.dart');
    expect(result.diagnostics, isEmpty);
  });

  tearDownAll(() => project.dispose());

  test('says why a class of the project has to be registered', () {
    expect(
      {
        for (final provider in result.app.providers)
          provider.type.getDisplayString(): provider.obstacle,
      },
      {
        'ServerController': null,
        'Everything': null,
        'Contract': 'it is abstract',
        'Shape': 'it is abstract',
        'Mode': 'it is an enum',
        'Tracked': 'it is a mixin',
        'Box<int>': 'it is generic',
        'Named': 'it has no public unnamed constructor',
        'Keeper': 'its constructor takes _Secret, which is private',
        'Records': 'its constructor takes (int, _Secret), which generated '
            'code cannot name',
        'Local': null,
        'ThingsController': 'it has no public unnamed constructor',
      },
    );
  });

  test('generates code that analyzes cleanly', () async {
    final manifest = p.join(project.output, ManifestEmitter.file);
    final problems = await GeneratedCode.problems([manifest]);
    expect(problems[manifest], isEmpty);
    expect(GeneratedCode.hasComments(manifest), isFalse);
    expect(GeneratedCode.declarations(manifest), hasLength(1));
  });

  test('the server lists every missing registration with its reason', () async {
    final entry = await Process.run(
      DartSdk.dart,
      [
        '--packages=${project.packageConfig}',
        p.join(project.output, 'server.dart'),
      ],
      workingDirectory: project.root,
    );
    expect(entry.exitCode, 0, reason: '${entry.stdout}${entry.stderr}');
    String line(String type, [String reason = '']) =>
        'ServerController -> Everything needs $type, which is not registered.'
        '$reason Register it in Bindings.dependencies() with '
        'Injector().put<$type>(() => ...).';
    expect(LineSplitter.split('${entry.stdout}'), [
      line('Contract', ' Ratel cannot build it because it is abstract.'),
      line('Shape', ' Ratel cannot build it because it is abstract.'),
      line('Mode', ' Ratel cannot build it because it is an enum.'),
      line('Tracked', ' Ratel cannot build it because it is a mixin.'),
      line('Box<int>', ' Ratel cannot build it because it is generic.'),
      line(
        'Named',
        ' Ratel cannot build it because it has no public unnamed constructor.',
      ),
      line(
        'Keeper',
        ' Ratel cannot build it because its constructor takes _Secret, which '
            'is private.',
      ),
      line(
        'Records',
        ' Ratel cannot build it because its constructor takes (int, _Secret), '
            'which generated code cannot name.',
      ),
      line('RemoteClient'),
      'ServerController -> Everything needs DateTime, which is not registered. '
          'Register Everything itself in Bindings.dependencies() with '
          'Injector().put<Everything>(() => Everything(...)).',
      line('List<Contract>'),
      line('(int, String)'),
      'ServerController -> Everything needs () => void, which is not '
          'registered. Register it in Bindings.dependencies() with '
          'Injector().put and that function type as its type argument.',
      'ThingsController is not registered. Ratel cannot build it because it '
          'has no public unnamed constructor. Register it in '
          'Bindings.dependencies() with '
          'Injector().put<ThingsController>(() => ...).',
    ]);
  });
}
