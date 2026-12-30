import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:ratel/src/validation/field_error_log.dart';
import 'package:ratel/src/validation/field_path.dart';
import 'package:test/test.dart';

import '../support/fixtures/constraints/uppercase.dart';
import '../support/rejections.dart';

void main() {
  late FieldReport report;

  setUp(() => report = FieldReport());

  test('collects the problems of every place it hands out', () {
    expect(report.verify, returnsNormally);
    final items = report.field('items');
    items.item(0).field('name').missing();
    items.item(1).mistyped('an integer');
    report.field('prices').entry('en').missing();
    expect(
      report.verify,
      Rejections.all(const [
        FieldError(
          field: 'items[0].name',
          rule: 'required',
          message: 'is required',
        ),
        FieldError(
          field: 'items[1]',
          rule: 'type',
          message: 'must be an integer',
        ),
        FieldError(
          field: 'prices["en"]',
          rule: 'required',
          message: 'is required',
        ),
      ]),
    );
  });

  test('tells whether something failed since a mark', () {
    final before = report.mark;
    expect(report.failedSince(before), isFalse);
    report.field('name').missing();
    expect(report.failedSince(before), isTrue);
    expect(report.failedSince(report.mark), isFalse);
  });

  test('places the errors of a nested failure under its own path', () {
    report.field('owner').include(const ValidationException([
          FieldError(field: 'address.street', rule: 'a', message: 'b'),
          FieldError(field: '[0]', rule: 'a', message: 'b'),
          FieldError(field: '', rule: 'a', message: 'b'),
        ]));
    expect(
      report.verify,
      Rejections.all(const [
        FieldError(field: 'owner.address.street', rule: 'a', message: 'b'),
        FieldError(field: 'owner[0]', rule: 'a', message: 'b'),
        FieldError(field: 'owner', rule: 'a', message: 'b'),
      ]),
    );
  });

  group('a refused body', () {
    test('answers with a detail when nothing else is wrong', () {
      report.refusedBody(Uri);
      expect(
        report.verify,
        throwsA(isA<BadRequestException>()
            .having((e) => e, 'type', isNot(isA<ValidationException>()))
            .having((e) => e.message, 'message',
                'Request body does not match Uri')),
      );
    });

    test('keeps the errors found before and after it', () {
      report.field('limit').missing();
      report.refusedBody(Uri);
      report.field('page').missing();
      expect(
        report.verify,
        throwsA(isA<ValidationException>()
            .having(
                (e) => e.message, 'message', 'Request body does not match Uri')
            .having((e) => [for (final error in e.errors) error.field],
                'fields', ['limit', 'page'])),
      );
    });
  });

  test('is too deep past the deepest level it reads', () {
    var at = report;
    for (var level = 0; level < FieldPath.maxDepth; level++) {
      at = at.item(0);
    }
    expect(at.isTooDeep, isFalse);
    expect(at.field('next').isTooDeep, isTrue);
  });

  group('check', () {
    test('reports every violated constraint of a value', () {
      report.field('code').check(
        'a',
        const [Uppercase(), Size(max: 5), Size(min: 2, message: 'too short')],
      );
      expect(
        report.verify,
        Rejections.all(const [
          FieldError(
            field: 'code',
            rule: 'uppercase',
            message: 'must be in upper case',
          ),
          FieldError(field: 'code', rule: 'size', message: 'too short'),
        ]),
      );
    });

    test('skips null', () {
      report.field('code').check(null, const [NotBlank()]);
      expect(report.verify, returnsNormally);
    });

    test('names the constraint and the field when a check throws', () {
      expect(
        () => report.field('user').field('age').check('x', const [Min(1)]),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          startsWith('The constraint Min threw while it checked "user.age": '),
        )),
      );
    });
  });

  group('is full', () {
    test('after a bounded number of errors', () {
      for (var index = 0; index < FieldErrorLog.maxErrors; index++) {
        expect(report.isFull, isFalse);
        report.item(index).missing();
      }
      expect(report.isFull, isTrue);
      expect(report.failedSince(report.mark), isTrue);
      report.field('last').missing();
      expect(report.mark, FieldErrorLog.maxErrors);
    });

    test('sooner when objects deep inside the body refuse their values', () {
      var deep = report;
      for (var depth = 0; depth < 1000; depth++) {
        deep = deep.field('next');
      }
      while (!report.isFull) {
        deep.refused(Object);
      }
      expect(report.mark, FieldErrorLog.maxUnwoundLevels ~/ 1000);

      final flat = FieldReport();
      for (var index = 0; index < 500; index++) {
        flat.field('rows').item(index).refused(Object);
      }
      expect(flat.isFull, isFalse);
    });
  });
}
