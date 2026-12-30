import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:test/test.dart';

import '../../support/scratch_project.dart';
import '../../support/scratch_relations.dart';

void main() {
  late ScratchProject project;
  late GenerationResult result;

  setUpAll(() async {
    project = await ScratchProject.create(
      'broken',
      ScratchRelations.broken,
      packages: {
        'ratel_orm': ScratchRelations.ormStub,
        'remote': ScratchRelations.remote,
      },
      framework: false,
    );
    result = await project.generate();
  });

  tearDownAll(() => project.dispose());

  List<(int, String)> located(String file) => [
        for (final diagnostic in result.diagnostics)
          if (diagnostic.code == DiagnosticCodes.entityRelationKey &&
              p.basename(diagnostic.path) == file)
            (diagnostic.line, diagnostic.message),
      ];

  test(
      'reports a key whose type differs from the id, a missing key and a key '
      'that is a relation', () {
    expect(located('keys.dart'), [
      (
        14,
        'Keys.writer matches Keys.writerId, of type String?, with the id '
            'User.id, of type int. Declare Keys.writerId as int?.',
      ),
      (
        16,
        'Keys.editor needs its foreign key in Keys.editorId, but Keys has no '
            'such column. Add a field editorId of type int to Keys, or name '
            "the field that holds the key with @ManyToOne(field: '...').",
      ),
      (
        18,
        'Keys.reviewer looks for its foreign key in Keys.writer, but that is '
            'a relation, not a column. Name the field that holds the key with '
            "@ManyToOne(field: 'writerId').",
      ),
      (
        20,
        'Keys.posts needs its foreign key in Post.keysId, but Post has no '
            'such column. Add a field keysId of type int to Post, or name the '
            "field that holds the key with @OneToMany(mappedBy: '...').",
      ),
      (
        22,
        'Keys.approver looks for its foreign key in Keys.approver, but that '
            'is a relation, not a column. Name the field that holds the key '
            "with @ManyToOne(field: '...').",
      ),
    ]);
  });

  test('suggests the key when mappedBy names the relation, as in JPA', () {
    expect(located('user.dart'), [
      (
        12,
        'User.posts looks for its foreign key in Post.author, but that is a '
            'relation, not a column. Name the field that holds the key with '
            "@OneToMany(mappedBy: 'authorId').",
      ),
    ]);
  });

  test('suggests the key the other side already uses', () {
    expect(located('team.dart'), [
      (
        12,
        'Team.members needs its foreign key in Member.teamId, but Member has '
            'no such column. Add a field teamId of type int to Member, or '
            'name the field that holds the key with '
            "@OneToMany(mappedBy: 'squadId').",
      ),
    ]);
    expect(located('member.dart'), isEmpty);
  });

  test('explains a key that names a column, no column or nothing', () {
    expect(located('misnamed.dart'), [
      (
        26,
        'Misnamed.editor sets an empty foreign key with '
            "@ManyToOne(field: ''). Name the field that holds the key, or "
            'remove field: to use "editorId".',
      ),
      (
        28,
        'Misnamed.posts sets an empty foreign key with '
            "@OneToMany(mappedBy: ''). Name the field that holds the key, or "
            'remove mappedBy: to use "misnamedId".',
      ),
      (
        18,
        'Misnamed.writer looks for its foreign key in Misnamed.writer_id, but '
            'that is the column of the field writerKey. Name the field with '
            "@ManyToOne(field: 'writerKey').",
      ),
      (
        20,
        'Misnamed.reviewer looks for its foreign key in Misnamed.reviewer_id, '
            'but that is the column of the field reviewerId. Name the field '
            "with @ManyToOne(field: 'reviewerId').",
      ),
      (
        22,
        'Misnamed.owner looks for its foreign key in Misnamed.ownerId, but '
            'that field is marked @Transient(), so it is not a column. Remove '
            '@Transient() from it, or name the field that holds the key with '
            "@ManyToOne(field: '...').",
      ),
      (
        24,
        'Misnamed.approver looks for its foreign key in Misnamed.approverId, '
            'but that is not a column. Make it a public instance field of '
            'type int, or name the field that holds the key with '
            "@ManyToOne(field: '...').",
      ),
      (
        30,
        'Misnamed.publisher looks for its foreign key in Misnamed.editor, but '
            'that is a relation, not a column. Name the field that holds the '
            "key with @ManyToOne(field: '...').",
      ),
    ]);
  });

  test('reports an inherited relation once for each key it needs', () {
    expect(located('followed.dart'), [
      (
        8,
        'Page.posts needs its foreign key in Post.pageId, but Post has no '
            'such column. Add a field pageId of type int to Post, or name the '
            "field that holds the key with @OneToMany(mappedBy: '...').",
      ),
      (
        10,
        'Page.pinned needs its foreign key in Post.followedId, but Post has '
            'no such column. Add a field followedId of type int to Post, or '
            'name the field that holds the key with '
            "@OneToMany(mappedBy: '...').",
      ),
      (
        12,
        'Page.owner needs its foreign key in Page.ownerId, but Page has no '
            'such column. Add a field ownerId of type int to Followed, or '
            'name the field that holds the key with '
            "@ManyToOne(field: '...').",
      ),
      (
        8,
        'Site.posts needs its foreign key in Post.siteId, but Post has no '
            'such column. Add a field siteId of type int to Post, or name the '
            "field that holds the key with @OneToMany(mappedBy: '...').",
      ),
    ]);
  });

  test('still checks the keys of an entity with other errors', () {
    expect(located('shapes.dart').map((found) => found.$1), [15]);
  });

  test('writes nothing', () {
    expect(result.hasErrors, isTrue);
    expect(result.files, isEmpty);
  });
}
