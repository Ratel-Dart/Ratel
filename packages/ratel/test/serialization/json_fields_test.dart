import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:test/test.dart';

import '../support/fixtures/codecs/comment_codec.dart';
import '../support/fixtures/constraints/uppercase.dart';
import '../support/fixtures/models/comment.dart';
import '../support/rejections.dart';

void main() {
  late FieldReport report;

  setUp(() => report = FieldReport());

  JsonFields of(Map<String, Object?> json) => JsonFields(json, report);

  test('has no errors when every value fits', () {
    final fields = of({'name': 'Ada'});
    expect(fields.required('name', JsonValues.string), 'Ada');
    expect(fields.hasErrors, isFalse);
    report.verify();
  });

  test('counts only the errors found since it was created', () {
    report.field('id').missing();
    final fields = of({});
    expect(fields.hasErrors, isFalse);
    fields.required('name', JsonValues.string);
    expect(fields.hasErrors, isTrue);
  });

  test('reports every problem in the order the fields were read', () {
    final fields = of({
      'count': 'many',
      'code': 'ab',
      'items': [
        {'row': 1},
        {'row': 'x', 'label': 3},
      ],
    });
    expect(fields.required('name', JsonValues.string), isNull);
    expect(fields.optional('count', JsonValues.integer), isNull);
    expect(
      fields.required(
        'code',
        JsonValues.string,
        constraints: const [Uppercase(), Size(min: 3)],
      ),
      'ab',
    );
    fields.required(
      'items',
      JsonValues.list(JsonValues.object((item) {
        item
          ..required('row', JsonValues.integer)
          ..required('label', JsonValues.string);
        return item.hasErrors ? null : item;
      })),
    );
    expect(
      report.verify,
      Rejections.all(const [
        FieldError(field: 'name', rule: 'required', message: 'is required'),
        FieldError(
          field: 'count',
          rule: 'type',
          message: 'must be an integer',
        ),
        FieldError(
          field: 'code',
          rule: 'uppercase',
          message: 'must be in upper case',
        ),
        FieldError(
          field: 'code',
          rule: 'size',
          message: 'size must be at least 3',
        ),
        FieldError(
          field: 'items[0].label',
          rule: 'required',
          message: 'is required',
        ),
        FieldError(
          field: 'items[1].row',
          rule: 'type',
          message: 'must be an integer',
        ),
        FieldError(
          field: 'items[1].label',
          rule: 'type',
          message: 'must be a string',
        ),
      ]),
    );
  });

  group('required', () {
    test('rejects a null and a blank scalar as missing', () {
      of({'a': null, 'b': ' '})
        ..required('a', JsonValues.string)
        ..required('b', JsonValues.integer);
      expect(
        report.verify,
        Rejections.all(const [
          FieldError(field: 'a', rule: 'required', message: 'is required'),
          FieldError(field: 'b', rule: 'required', message: 'is required'),
        ]),
      );
    });
  });

  group('given', () {
    test('skips an absent key and rejects a null one', () {
      final fields = of({'b': null});
      expect(fields.given('a', JsonValues.integer), isNull);
      report.verify();
      fields.given('b', JsonValues.integer);
      expect(
        report.verify,
        Rejections.only('required', 'is required', field: 'b'),
      );
    });
  });

  group('optional', () {
    test('reads null for a missing, null or blank value', () {
      final fields = of({'b': null, 'c': ''});
      for (final key in ['a', 'b', 'c']) {
        expect(fields.optional(key, JsonValues.integer), isNull, reason: key);
      }
      report.verify();
    });

    test('uses absent only when the key is missing', () {
      final fields = of({'b': null});
      expect(fields.optional('a', JsonValues.integer, absent: 5), 5);
      expect(fields.optional('b', JsonValues.integer, absent: 5), isNull);
    });

    test('skips the constraints of a null value but not of absent', () {
      of({}).optional('a', JsonValues.integer, constraints: const [Min(1)]);
      report.verify();
      of({}).optional(
        'a',
        JsonValues.integer,
        absent: 0,
        constraints: const [Min(1)],
      );
      expect(
        report.verify,
        Rejections.only('min', 'must be at least 1', field: 'a'),
      );
    });
  });

  group('defaulted', () {
    test('falls back for a missing, null or blank value', () {
      final fields = of({'b': null, 'c': ''});
      for (final key in ['a', 'b', 'c']) {
        expect(fields.defaulted(key, JsonValues.integer, 7), 7, reason: key);
      }
      report.verify();
    });

    test('reports a bad value instead of falling back', () {
      final fields = of({'a': 'x'});
      expect(fields.defaulted('a', JsonValues.integer, 7), isNull);
      expect(
        report.verify,
        Rejections.only('type', 'must be an integer', field: 'a'),
      );
    });

    test('checks the constraints on the fallback too', () {
      of({}).defaulted(
        'name',
        JsonValues.string,
        '',
        constraints: const [NotBlank()],
      );
      expect(
        report.verify,
        Rejections.only('notBlank', 'must not be blank', field: 'name'),
      );
    });
  });

  group('the size of a collection with a bad item', () {
    List<FieldError> errors(
      Object? json,
      void Function(JsonFields fields) read,
    ) {
      final report = FieldReport();
      read(JsonFields({'a': json}, report));
      try {
        report.verify();
        return const [];
      } on ValidationException catch (failure) {
        return failure.errors;
      }
    }

    test('is checked with the item', () {
      expect(
        errors(
          ['a', 'b', 3],
          (fields) => fields.required(
            'a',
            JsonValues.list(JsonValues.string),
            constraints: const [NotBlank(), Size(max: 2)],
          ),
        ),
        const [
          FieldError(field: 'a[2]', rule: 'type', message: 'must be a string'),
          FieldError(
            field: 'a',
            rule: 'size',
            message: 'size must be at most 2',
          ),
        ],
      );
      expect(
        errors(
          {'x': 'y'},
          (fields) => fields.optional(
            'a',
            JsonValues.map(JsonValues.integer),
            constraints: const [Size(min: 2, message: 'too few')],
          ),
        ).last,
        const FieldError(field: 'a', rule: 'size', message: 'too few'),
      );
    });

    test('says nothing about a set that may still shrink', () {
      final read = JsonValues.set(JsonValues.string);
      expect(
        errors(
          ['a', 'a', 3],
          (fields) => fields.required(
            'a',
            read,
            constraints: const [Size(max: 2)],
          ),
        ),
        hasLength(1),
      );
      expect(
        errors(
          ['a', 3],
          (fields) => fields.required(
            'a',
            read,
            constraints: const [Size(min: 3)],
          ),
        ).last.rule,
        'size',
      );
    });

    test('is not measured on a value of another kind', () {
      expect(
        errors(
          {'x': 1},
          (fields) => fields.required(
            'a',
            JsonValues.list(JsonValues.string),
            constraints: const [Size(min: 5)],
          ),
        ),
        const [
          FieldError(field: 'a', rule: 'type', message: 'must be a JSON array'),
        ],
      );
      expect(
        errors(
          [1],
          (fields) => fields.required(
            'a',
            JsonValues.string,
            constraints: const [Size(min: 5)],
          ),
        ),
        const [
          FieldError(field: 'a', rule: 'type', message: 'must be a string'),
        ],
      );
    });
  });

  group('check', () {
    test('reports a violated constraint of a value read elsewhere', () {
      of({})
        ..check('age', 12, const [Min(18)])
        ..check('email', null, const [Email()]);
      expect(
        report.verify,
        Rejections.only('min', 'must be at least 18', field: 'age'),
      );
    });
  });

  test('prefixes the errors a nested decoder throws itself', () {
    of({'owner': <String, Object?>{}}).required(
      'owner',
      JsonValues.object<Object>((fields) => throw const ValidationException([
            FieldError(field: 'email', rule: 'unique', message: 'is taken'),
            FieldError(field: '', rule: 'owner', message: 'is locked'),
          ])),
    );
    expect(
      report.verify,
      Rejections.all(const [
        FieldError(field: 'owner.email', rule: 'unique', message: 'is taken'),
        FieldError(field: 'owner', rule: 'owner', message: 'is locked'),
      ]),
    );
  });

  group('a deeply nested body', () {
    const depth = 1000;
    final decode = CommentCodec.definition.decode!;

    (Duration, int) timed(Map<String, Object?> json) {
      final report = FieldReport();
      final watch = Stopwatch()..start();
      decode(JsonFields(json, report));
      return (watch.elapsed, report.mark);
    }

    Map<String, Object?> nested(
      Map<String, Object?> leaf,
      Map<String, Object?> Function(Map<String, Object?> child) around,
    ) {
      var json = leaf;
      for (var level = 0; level < depth; level++) {
        json = around(json);
      }
      return json;
    }

    test('costs about the same when its innermost value is bad', () {
      Map<String, Object?> body(Object? text) => {
            'text': 'root',
            'replies': [
              for (var chain = 0; chain < 20; chain++)
                nested(
                  {'text': text},
                  (child) => {'text': 'a', 'parent': child},
                ),
            ],
          };
      final (valid, none) = timed(body('a'));
      final (invalid, found) = timed(body(3));
      expect(none, 0);
      expect(found, 20);
      expect(
        invalid,
        lessThan(valid * 10 + const Duration(milliseconds: 500)),
      );
    });

    test('is given up on when its objects keep refusing their values', () {
      final (elapsed, found) = timed(nested(
        {'text': 'a'},
        (child) => {
          'text': 'a',
          'replies': [
            {'text': 'refused'},
          ],
          'parent': child,
        },
      ));
      expect(found, inInclusiveRange(1, depth - 1));
      expect(elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('is read whole when nothing is wrong', () {
      final json = nested(
        {'text': 'leaf'},
        (child) => {'text': 'a', 'parent': child},
      );
      Comment? comment = decode(of(json));
      report.verify();
      var levels = 0;
      while (comment?.parent != null) {
        comment = comment?.parent;
        levels++;
      }
      expect(levels, depth);
      expect(comment?.text, 'leaf');
    });
  });
}
