import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:test/test.dart';

import '../../support/scratch_entities.dart';
import '../../support/scratch_project.dart';
import '../../support/scratch_relations.dart';

void main() {
  Future<GenerationResult> generate(
    Map<String, String> files,
    Map<String, Map<String, String>> packages,
  ) async {
    final project = await ScratchProject.create(
      'library',
      files,
      packages: packages,
      framework: false,
    );
    addTearDown(project.dispose);
    return project.generate();
  }

  test('accepts known paths, dynamic values and unrelated methods', () async {
    final result = await generate(
      ScratchRelations.blog,
      {'ratel_orm': ScratchRelations.ormStub},
    );
    expect(result.diagnostics, isEmpty);
  });

  test('leaves an app on a ratel_orm without include alone', () async {
    final result = await generate(
      ScratchRelations.withoutInclude,
      {'ratel_orm': ScratchEntities.ormStub},
    );
    expect(result.diagnostics, isEmpty);
  });

  test('reports each unknown path and lists the relations', () async {
    final result = await generate(
      ScratchRelations.broken,
      {
        'ratel_orm': ScratchRelations.ormStub,
        'remote': ScratchRelations.remote,
      },
    );
    final found = [
      for (final diagnostic in result.diagnostics)
        if (diagnostic.code == DiagnosticCodes.repositoryUnknownInclude)
          diagnostic,
    ];
    String unknown(String path, [String? name]) =>
        'Cannot include "$path": Post has no relation "${name ?? path}". '
        'The relations of Post are "author".';
    expect(
      [
        for (final diagnostic in found)
          (p.basename(diagnostic.path), diagnostic.line, diagnostic.message),
      ],
      [
        ('post_repository.dart', 8, unknown('writer')),
        ('post_repository.dart', 10, unknown('authorId')),
        ('post_repository.dart', 14, unknown('latest')),
        ('post_repository.dart', 18, unknown('loaded')),
        ('post_repository.dart', 22, unknown('typed')),
        ('post_repository.dart', 30, unknown('nested')),
        ('post_service.dart', 14, unknown('author.posts.title', 'title')),
        ('post_service.dart', 15, unknown('comments')),
        ('post_service.dart', 16, unknown('reviews')),
        ('post_service.dart', 17, unknown('spread')),
        ('post_service.dart', 21, unknown('generic')),
      ],
    );
    final repository =
        ScratchRelations.broken['lib/repositories/post_repository.dart']!;
    expect(
      repository
          .split('\n')[found.first.line - 1]
          .substring(found.first.column - 1),
      startsWith("'writer'"),
    );
  });
}
