import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:ratel/src/validation/field_path.dart';
import 'package:test/test.dart';

import '../support/fixtures/models/comment.dart';
import '../support/fixtures/models/draft.dart';
import '../support/rejections.dart';

void main() {
  void checkComment(Comment value, Inspection inspection) {
    inspection
      ..check('text', () => value.text, const [NotBlank()])
      ..nested('parent', () => value.parent, checkComment)
      ..nested('replies', () => value.replies, Inspection.items(checkComment))
      ..nested(
        'byAuthor',
        () => value.byAuthor,
        Inspection.entries(Inspection.items(checkComment)),
      );
  }

  void checkDraft(Draft value, Inspection inspection) {
    inspection
      ..check('title', () => value.title, const [NotBlank()])
      ..check('number', () => value.number, const [Min(1)])
      ..nested('summary', () => value.summary, checkComment)
      ..nested('review', () => value.review, checkComment);
  }

  List<FieldError> errorsOf<T extends Object>(T value, ValueCheck<T> check) {
    final report = FieldReport();
    Inspection(report).visit(value, check);
    try {
      report.verify();
      return const [];
    } on ValidationException catch (failure) {
      return failure.errors;
    }
  }

  List<String> inspect(Comment comment) =>
      [for (final error in errorsOf(comment, checkComment)) error.field];

  test('finds the problems of nested, listed and mapped objects', () {
    final blank = Comment(' ');
    expect(inspect(Comment('a', replies: [Comment('b')])), isEmpty);
    expect(
      inspect(Comment(
        '',
        parent: Comment(''),
        replies: [Comment('ok'), Comment('')],
        byAuthor: {
          'ada': [blank],
        },
      )),
      ['text', 'parent.text', 'replies[1].text', 'byAuthor["ada"][0].text'],
    );
  });

  test('visits an object once, so a cycle ends', () {
    final reply = Comment('');
    final comment = Comment('', replies: [reply, reply]);
    reply.parent = comment;
    expect(inspect(comment), ['text', 'replies[0].text']);
  });

  test('stops when the report is full', () {
    final comment = Comment('a', replies: [
      for (var index = 0; index < 3000; index++) Comment(''),
    ]);
    expect(inspect(comment), hasLength(1000));
  });

  test('refuses an object below the deepest level it reads', () {
    Comment chain(int levels) {
      var comment = Comment('');
      for (var level = 0; level < levels; level++) {
        comment = Comment('a', parent: comment);
      }
      return comment;
    }

    expect(
      errorsOf(chain(FieldPath.maxDepth - 1), checkComment).single.rule,
      'notBlank',
    );
    final errors = errorsOf(chain(FieldPath.maxDepth * 20), checkComment);
    expect(
      {for (final error in errors) '${error.rule} ${error.message}'},
      {'depth must not be nested more than 500 levels deep'},
    );
  });

  group('a member that throws when it is read', () {
    test('is skipped when it is a late field nobody set', () {
      expect(errorsOf(Draft(review: Comment('ok')), checkDraft), isEmpty);
    });

    test('is still checked once the late field is set', () {
      final draft = Draft()
        ..title = ' '
        ..number = 0
        ..summary = Comment('');
      expect(
        [for (final error in errorsOf(draft, checkDraft)) error.field],
        ['title', 'number', 'summary.text'],
      );
    });

    test('is skipped when Ratel only follows it to what it holds', () {
      expect(errorsOf(Draft(), checkDraft), isEmpty);
    });

    test('is refused when its constraint cannot be checked', () {
      void checkPages(Draft value, Inspection inspection) => inspection
        ..check('reviewer', () => value.reviewer, const [NotBlank()])
        ..check('pageCount', () => value.pageCount, const [Min(1)])
        ..check('pages', () => value.pages, const [Size(max: 2)]);
      expect(errorsOf(Draft(pages: 'many'), checkPages), const [
        FieldError(
          field: 'reviewer',
          rule: 'type',
          message: 'must be a valid String',
        ),
        FieldError(
          field: 'pageCount',
          rule: 'type',
          message: 'must be a valid int',
        ),
        FieldError(
          field: 'pages',
          rule: 'size',
          message: 'size must be at most 2',
        ),
      ]);
    });

    test('lets an error the values do not cause through', () {
      expect(
        () => errorsOf(
          Draft(),
          (value, inspection) =>
              inspection.check('broken', () => value.broken, const [Min(1)]),
        ),
        throwsStateError,
      );
    });
  });

  test('is what a decoder of a finished object runs', () {
    final report = FieldReport();
    final comment = Comment('');
    final fields = JsonFields(const {}, report);
    expect(fields.inspected(comment, checkComment), same(comment));
    expect(fields.hasErrors, isTrue);
    expect(
      report.verify,
      Rejections.only('notBlank', 'must not be blank', field: 'text'),
    );
  });
}
