import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/emit/manifest_emitter.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:test/test.dart';

import '../support/generated_code.dart';
import '../support/scratch_project.dart';
import '../support/scratch_relations.dart';

void main() {
  late ScratchProject project;
  late GenerationResult result;

  setUpAll(() async {
    project = await ScratchProject.create(
      'newspaper',
      ScratchRelations.newspaper,
      packages: {'ratel_orm': ScratchRelations.ormStub},
    );
    result = await project.generate(write: true, entrypoint: 'bin/server.dart');
  });

  tearDownAll(() => project.dispose());

  test('entities that reference each other get one codec each', () async {
    expect(result.diagnostics, isEmpty);
    expect(
      result.app.dtos.map((dto) => dto.type.getDisplayString()),
      unorderedEquals(['Post', 'User', 'Comment']),
    );
    final manifest = p.join(project.output, ManifestEmitter.file);
    final problems = await GeneratedCode.problems([manifest]);
    expect(problems[manifest], isEmpty);
  });

  test('a relation that was not loaded is null, a loaded one is nested',
      () async {
    final probe = await project.run('tool/probe.dart');
    expect(probe.exitCode, 0, reason: '${probe.stdout}${probe.stderr}');
    const plain = {
      'id': 1,
      'title': 'Hi',
      'authorId': 7,
      'author': null,
      'comments': null,
    };
    expect(jsonDecode('${probe.stdout}'), {
      'plain': plain,
      'loaded': [
        {
          ...plain,
          'author': {
            'id': 7,
            'name': 'Ada',
            'posts': [plain],
          },
          'comments': [
            {
              'id': 3,
              'body': 'Nice',
              'postId': 1,
              'writerId': 7,
              'author': {'id': null, 'name': 'Bob', 'posts': <Object?>[]},
              'post': null,
            },
          ],
        },
      ],
      'decoded': {
        ...plain,
        'id': null,
        'title': 'New',
        'author': {'id': null, 'name': 'Ada', 'posts': <Object?>[]},
      },
    });
  });
}
