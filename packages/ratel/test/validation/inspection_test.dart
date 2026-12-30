import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/models/comment.dart';
import '../support/rejections.dart';

void main() {
  void checkComment(Comment value, Inspection inspection) {
    inspection
      ..check('text', value.text, const [NotBlank()])
      ..nested('parent', value.parent, checkComment)
      ..nested('replies', value.replies, Inspection.items(checkComment))
      ..nested(
        'byAuthor',
        value.byAuthor,
        Inspection.entries(Inspection.items(checkComment)),
      );
  }

  List<String> inspect(Comment comment) {
    final report = FieldReport();
    Inspection(report).visit(comment, checkComment);
    try {
      report.verify();
      return const [];
    } on ValidationException catch (failure) {
      return [for (final error in failure.errors) error.field];
    }
  }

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
