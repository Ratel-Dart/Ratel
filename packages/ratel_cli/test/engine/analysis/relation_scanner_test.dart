import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/diagnostics/ratel_diagnostic.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:ratel_cli/src/engine/model/relation_kind.dart';
import 'package:ratel_cli/src/engine/model/scanned_entity.dart';
import 'package:test/test.dart';

import '../../support/scratch_entities.dart';
import '../../support/scratch_project.dart';
import '../../support/scratch_relations.dart';

void main() {
  late ScratchProject blog;
  late ScratchProject broken;
  late GenerationResult mapped;
  late GenerationResult faulty;

  setUpAll(() async {
    blog = await ScratchProject.create(
      'blog',
      ScratchRelations.blog,
      packages: {'ratel_orm': ScratchRelations.ormStub},
      framework: false,
    );
    broken = await ScratchProject.create(
      'broken',
      ScratchRelations.broken,
      packages: {
        'ratel_orm': ScratchRelations.ormStub,
        'remote': ScratchRelations.remote,
      },
      framework: false,
    );
    mapped = await blog.generate();
    faulty = await broken.generate();
  });

  tearDownAll(() async {
    await blog.dispose();
    await broken.dispose();
  });

  ScannedEntity entity(String name) =>
      mapped.app.entities.singleWhere((entity) => entity.name == name);

  List<(String, RelationKind, String, String?)> relations(String name) => [
        for (final relation in entity(name).relations)
          (relation.field, relation.kind, relation.key, relation.target.name),
      ];

  List<RatelDiagnostic> reported(String code, String file) => [
        for (final diagnostic in faulty.diagnostics)
          if (diagnostic.code == code && p.basename(diagnostic.path) == file)
            diagnostic,
      ];

  List<(int, String)> located(String code, String file) => [
        for (final diagnostic in reported(code, file))
          (diagnostic.line, diagnostic.message),
      ];

  test('maps every relation without diagnostics', () {
    expect(mapped.diagnostics, isEmpty);
  });

  test('reads both kinds with their default and explicit keys', () {
    expect(relations('Post'), [
      ('author', RelationKind.manyToOne, 'authorId', 'User'),
      ('comments', RelationKind.oneToMany, 'postId', 'Comment'),
    ]);
    expect(relations('User'), [
      ('posts', RelationKind.oneToMany, 'authorId', 'Post'),
    ]);
  });

  test('reads relations declared by a primary constructor', () {
    expect(relations('Comment'), [
      ('author', RelationKind.manyToOne, 'writerId', 'User'),
      ('post', RelationKind.manyToOne, 'postId', 'Post'),
    ]);
  });

  test('takes inherited relations and lowers the capitals of an acronym', () {
    expect(relations('HTTPLink'), [
      ('owner', RelationKind.manyToOne, 'ownerId', 'User'),
      ('visits', RelationKind.oneToMany, 'httpLinkId', 'Visit'),
    ]);
  });

  test('accepts an entity that relates to itself', () {
    expect(relations('Category'), [
      ('parent', RelationKind.manyToOne, 'parentId', 'Category'),
      ('children', RelationKind.oneToMany, 'parentId', 'Category'),
    ]);
  });

  test('keeps relations out of the columns', () {
    expect(
      entity('Post').columns.map((column) => column.field),
      ['id', 'title', 'authorId'],
    );
    expect(
      entity('HTTPLink').columns.map((column) => column.field),
      ['ownerId', 'id'],
    );
    expect(entity('Label').relations, isEmpty);
  });

  test('passes relations to the constructor and assigns the rest', () {
    expect(
      entity('Post')
          .construction
          .arguments
          .map((argument) => argument.property),
      ['id', 'title', 'authorId', 'author', 'comments'],
    );
    expect(
      entity('HTTPLink').construction.assignments.map((field) => field.name),
      ['ownerId', 'owner', 'visits'],
    );
  });

  test('reports a relation to something that is not an @Entity', () {
    final found = located(DiagnosticCodes.entityRelationType, 'strangers.dart');
    expect(found, [
      (
        13,
        'Strangers.plain has type Plain?, and Plain is not an @Entity. '
            'Annotate Plain with @Entity() and mark its primary key with '
            '@Id(), or remove @ManyToOne().',
      ),
      (
        15,
        'Strangers.dates has type List<DateTime>?, and DateTime is not an '
            '@Entity. Point it at a concrete @Entity class of this project, '
            'or remove @OneToMany().',
      ),
      (
        17,
        'Strangers.remote has type Remote?, and Remote is an @Entity declared '
            'outside this project. Ratel generates entity mappers only for '
            'the classes in lib/ and next to the entrypoint, so move Remote '
            'into this project.',
      ),
      (
        19,
        'Strangers.count has type int?, but @OneToMany() loads a List of '
            'entities. Declare it as a List of an @Entity class, or remove '
            '@OneToMany().',
      ),
    ]);
  });

  test('leaves an unresolved relation type to the analyzer', () {
    final codes = [
      for (final diagnostic in faulty.diagnostics)
        if (p.basename(diagnostic.path) == 'strangers.dart' &&
            diagnostic.line == 21)
          diagnostic.code,
    ];
    expect(codes, ['undefined_class']);
  });

  test('reports a relation whose type does not fit its annotation', () {
    final found = located(DiagnosticCodes.entityRelationType, 'shapes.dart');
    expect(found, [
      (
        13,
        'Shapes.eager has type User, but a relation is null until a query '
            'includes it. Declare it as User?.',
      ),
      (
        17,
        'Shapes.many has type List<Post>?, but @ManyToOne() points at one '
            'entity. Mark it @OneToMany() instead, or declare it as Post?.',
      ),
      (
        19,
        'Shapes.one has type Post?, but @OneToMany() loads a List of '
            'entities. Mark it @ManyToOne() instead, or declare it as '
            'List<Post>?.',
      ),
      (
        21,
        'Shapes.unique has type Set<Post>?, but @OneToMany() loads a List of '
            'entities. Declare it as List<Post>?.',
      ),
      (
        23,
        'Shapes.holes has type List<Post?>?, but @OneToMany() loads a List '
            'of entities. Declare it as List<Post>?.',
      ),
    ]);
  });

  test('reports a constructor parameter that cannot take its relation', () {
    expect(located(DiagnosticCodes.entityRelationType, 'strict.dart'), [
      (
        7,
        'The constructor parameter user of Strict has type User, which cannot '
            'take the relation Strict.user. Declare it as User?.',
      ),
    ]);
  });

  test('reports a relation nothing can set', () {
    expect(located(DiagnosticCodes.entityUnsettableField, 'frozen.dart'), [
      (
        13,
        'Frozen.user is final and not a constructor parameter, so Ratel '
            'cannot set the relation it loads. Add it to the constructor of '
            'Frozen.',
      ),
    ]);
  });

  test('reports a relation marked as something else too', () {
    final found =
        located(DiagnosticCodes.ormAnnotationMisplaced, 'conflicted.dart');
    expect(found, [
      (
        12,
        'Conflicted.first is marked @ManyToOne() and @Id(), but a relation is '
            'not a column: its foreign key is a field of its own. Keep only '
            'one of them.',
      ),
      (
        15,
        'Conflicted.second is marked @ManyToOne() and @Column(), but a '
            'relation is not a column: its foreign key is a field of its own. '
            'Keep only one of them.',
      ),
      (
        18,
        'Conflicted.third is marked @OneToMany() and @Transient(), but a '
            'relation is not a column: its foreign key is a field of its own. '
            'Keep only one of them.',
      ),
      (
        21,
        'Conflicted.fourth is marked @ManyToOne() and @OneToMany(), but '
            '@ManyToOne() holds one entity and @OneToMany() a List of them. '
            'Keep only one of them.',
      ),
    ]);
    expect(reported(DiagnosticCodes.entityNoId, 'conflicted.dart'), isEmpty);
  });

  test('reports a private relation', () {
    final found =
        reported(DiagnosticCodes.entityPrivateField, 'secretive.dart');
    expect(found, hasLength(1));
    expect(found.single.isError, isTrue);
    expect(
      found.single.message,
      contains('Secretive._user is marked @ManyToOne(), but it is private'),
    );
  });

  test('reports a relation outside an entity', () {
    expect(located(DiagnosticCodes.ormAnnotationMisplaced, 'plain.dart'), [
      (
        7,
        '@ManyToOne() on Plain.user has no effect: Plain is not an @Entity. '
            'Annotate the class with @Entity() or remove the annotation.',
      ),
    ]);
  });

  test('suggests a relation for an unmarked field that holds entities', () {
    final found =
        located(DiagnosticCodes.entityUnsupportedType, 'unmarked.dart');
    expect(found, [
      (
        12,
        'Unmarked.user has type User, which Ratel cannot store in a column. '
            'User is an @Entity, so mark the field @ManyToOne() and declare '
            'it as User? to make it a relation, or mark the field '
            '@Transient() to keep it out of the table.',
      ),
      (
        13,
        'Unmarked.helper has type User?, which Ratel cannot store in a '
            'column. User is an @Entity, so mark the field @ManyToOne() to '
            'make it a relation, or mark the field @Transient() to keep it '
            'out of the table.',
      ),
      (
        14,
        'Unmarked.posts has type List<Post>?, which Ratel cannot store in a '
            'column. Post is an @Entity, so mark the field @OneToMany() to '
            'make it a relation, or mark the field @Transient() to keep it '
            'out of the table.',
      ),
    ]);
  });

  test('suggests no relation on a ratel_orm that has none', () async {
    final project = await ScratchProject.create(
      'library',
      ScratchRelations.withoutRelations,
      packages: {'ratel_orm': ScratchEntities.ormStub},
      framework: false,
    );
    addTearDown(project.dispose);
    final result = await project.generate();
    expect(result.diagnostics.map((diagnostic) => diagnostic.message), [
      'Tag.parent has type Tag?, which Ratel cannot store in a column. Use '
          'int, double, num, String, bool, DateTime, Uint8List, List<int> or '
          'an enum, each possibly nullable, or mark the field @Transient() to '
          'keep it out of the table.',
    ]);
  });
}
