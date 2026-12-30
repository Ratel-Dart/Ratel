import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:ratel/src/validation/field_error_log.dart';
import 'package:ratel/src/validation/field_path.dart';
import 'package:test/test.dart';

import '../support/fakes/counted_list.dart';
import '../support/fixtures/models/archive_status.dart';
import '../support/fixtures/models/letter.dart';
import '../support/fixtures/models/seat.dart';
import '../support/readings.dart';
import '../support/rejections.dart';

void main() {
  Matcher mistyped(String expected) =>
      Rejections.only('type', 'must be $expected');

  final status = JsonValues.enumeration(ArchiveStatus.values);

  group('null', () {
    test('counts as a missing value for every reader', () {
      final readers = <String, JsonReader<Object>>{
        'any': JsonValues.any,
        'string': JsonValues.string,
        'integer': JsonValues.integer,
        'real': JsonValues.real,
        'number': JsonValues.number,
        'boolean': JsonValues.boolean,
        'dateTime': JsonValues.dateTime,
        'uri': JsonValues.uri,
        'bigInt': JsonValues.bigInt,
        'enumeration': status,
        'object': JsonValues.object((fields) => fields.json),
        'list': JsonValues.list(JsonValues.string),
        'listOfNullable': JsonValues.listOfNullable(JsonValues.string),
        'set': JsonValues.set(JsonValues.string),
        'setOfNullable': JsonValues.setOfNullable(JsonValues.string),
        'map': JsonValues.map(JsonValues.string),
        'mapOfNullable': JsonValues.mapOfNullable(JsonValues.string),
      };
      for (final MapEntry(key: name, value: read) in readers.entries) {
        expect(Readings.of(read, null), isNull, reason: name);
      }
    });
  });

  group('a blank string', () {
    test('counts as a missing value for every non-string scalar', () {
      final readers = <String, JsonReader<Object>>{
        'integer': JsonValues.integer,
        'real': JsonValues.real,
        'number': JsonValues.number,
        'boolean': JsonValues.boolean,
        'dateTime': JsonValues.dateTime,
        'bigInt': JsonValues.bigInt,
        'enumeration': status,
      };
      for (final MapEntry(key: name, value: read) in readers.entries) {
        for (final blank in ['', ' ']) {
          expect(Readings.of(read, blank), isNull, reason: '$name "$blank"');
        }
      }
    });

    test('stays a value for a string', () {
      expect(Readings.of(JsonValues.string, ' '), ' ');
      expect(Readings.of(JsonValues.string, ''), '');
    });
  });

  group('any', () {
    test('returns the value as it is', () {
      expect(Readings.of(JsonValues.any, 0), 0);
      expect(Readings.of(JsonValues.any, false), false);
      expect(Readings.of(JsonValues.any, {'a': 1}), {'a': 1});
    });
  });

  group('string', () {
    test('returns a string', () {
      expect(Readings.of(JsonValues.string, 'hello'), 'hello');
    });

    test('rejects a value that is not a string', () {
      expect(() => Readings.of(JsonValues.string, 3), mistyped('a string'));
    });
  });

  group('integer', () {
    test('returns an int', () {
      expect(Readings.of(JsonValues.integer, 42), 42);
      expect(Readings.of(JsonValues.integer, -7), -7);
    });

    test('accepts a double without a fractional part', () {
      expect(Readings.of(JsonValues.integer, 3.0), allOf(isA<int>(), 3));
    });

    test('coerces a numeric string', () {
      expect(Readings.of(JsonValues.integer, '3'), 3);
      expect(Readings.of(JsonValues.integer, '-12'), -12);
      expect(Readings.of(JsonValues.integer, '4.0'), 4);
    });

    test('rejects a fractional or non-numeric value', () {
      for (final value in [3.5, '3.5', 'three', '0x10', true, 1e300]) {
        expect(
          () => Readings.of(JsonValues.integer, value),
          mistyped('an integer'),
          reason: '$value',
        );
      }
    });

    test('rejects a non-finite double', () {
      for (final value in [double.nan, double.infinity, 'NaN', 'Infinity']) {
        expect(
          () => Readings.of(JsonValues.integer, value),
          mistyped('an integer'),
          reason: '$value',
        );
      }
    });
  });

  group('real', () {
    test('returns a double', () {
      expect(Readings.of(JsonValues.real, 1.5), 1.5);
    });

    test('widens an int to a double', () {
      expect(Readings.of(JsonValues.real, 2), allOf(isA<double>(), 2.0));
    });

    test('coerces a numeric string', () {
      expect(Readings.of(JsonValues.real, '1.5'), 1.5);
      expect(Readings.of(JsonValues.real, '2'), allOf(isA<double>(), 2.0));
    });

    test('rejects a non-numeric value', () {
      for (final value in [
        'cheap',
        'NaN',
        'Infinity',
        false,
        [1]
      ]) {
        expect(
          () => Readings.of(JsonValues.real, value),
          mistyped('a number'),
          reason: '$value',
        );
      }
    });
  });

  group('number', () {
    test('keeps an int as an int and a double as a double', () {
      expect(Readings.of(JsonValues.number, 2), allOf(isA<int>(), 2));
      expect(Readings.of(JsonValues.number, 2.5), allOf(isA<double>(), 2.5));
    });

    test('coerces a numeric string', () {
      expect(Readings.of(JsonValues.number, '7'), allOf(isA<int>(), 7));
      expect(
          Readings.of(JsonValues.number, '7.25'), allOf(isA<double>(), 7.25));
    });

    test('rejects a non-numeric value', () {
      for (final value in ['seven', 'NaN', true]) {
        expect(
          () => Readings.of(JsonValues.number, value),
          mistyped('a number'),
          reason: '$value',
        );
      }
    });
  });

  group('boolean', () {
    test('returns a bool', () {
      expect(Readings.of(JsonValues.boolean, true), isTrue);
      expect(Readings.of(JsonValues.boolean, false), isFalse);
    });

    test('coerces "true" and "false" in any case', () {
      expect(Readings.of(JsonValues.boolean, 'true'), isTrue);
      expect(Readings.of(JsonValues.boolean, 'TRUE'), isTrue);
      expect(Readings.of(JsonValues.boolean, 'False'), isFalse);
    });

    test('reads the "on" a checked form checkbox sends as true', () {
      expect(Readings.of(JsonValues.boolean, 'on'), isTrue);
      expect(Readings.of(JsonValues.boolean, 'ON'), isTrue);
    });

    test('rejects any other value', () {
      for (final value in ['yes', '1', 'off', 1, 0]) {
        expect(
          () => Readings.of(JsonValues.boolean, value),
          mistyped('a boolean'),
          reason: '$value',
        );
      }
    });
  });

  group('dateTime', () {
    test('parses an ISO-8601 string', () {
      expect(
        Readings.of(JsonValues.dateTime, '2026-07-13T10:30:00.000Z'),
        DateTime.utc(2026, 7, 13, 10, 30),
      );
      expect(Readings.of(JsonValues.dateTime, '2026-07-13'),
          DateTime(2026, 7, 13));
    });

    test('rejects a value that is not an ISO-8601 string', () {
      for (final value in ['yesterday', 1720000000000]) {
        expect(
          () => Readings.of(JsonValues.dateTime, value),
          mistyped('an ISO-8601 date-time string'),
          reason: '$value',
        );
      }
    });
  });

  group('uri', () {
    test('parses a URI string', () {
      expect(
        Readings.of(JsonValues.uri, 'https://example.com/a?b=c'),
        Uri.parse('https://example.com/a?b=c'),
      );
    });

    test('rejects a value that is not a URI string', () {
      for (final value in ['http://[::1', 42]) {
        expect(
          () => Readings.of(JsonValues.uri, value),
          mistyped('a URI string'),
          reason: '$value',
        );
      }
    });
  });

  group('bigInt', () {
    test('widens an int', () {
      expect(Readings.of(JsonValues.bigInt, 42), BigInt.from(42));
    });

    test('parses a numeric string beyond the int range', () {
      expect(
        Readings.of(JsonValues.bigInt, '18446744073709551616'),
        BigInt.from(2).pow(64),
      );
      expect(Readings.of(JsonValues.bigInt, '-5'), BigInt.from(-5));
    });

    test('rejects a fractional or non-numeric value', () {
      for (final value in [1.5, 2.0, '1.5', 'big']) {
        expect(
          () => Readings.of(JsonValues.bigInt, value),
          mistyped('an integer'),
          reason: '$value',
        );
      }
    });
  });

  group('enumeration', () {
    test('finds a value by its name', () {
      expect(Readings.of(status, 'archived'), ArchiveStatus.archived);
    });

    test('rejects an unknown name listing the allowed ones', () {
      for (final value in ['deleted', 'ARCHIVED', 1]) {
        expect(
          () => Readings.of(status, value),
          mistyped('one of active, archived'),
          reason: '$value',
        );
      }
    });

    test('lists only the first names of a long enum', () {
      expect(
        () => Readings.of(JsonValues.enumeration(Letter.values), 'z'),
        mistyped('one of a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, '
            's, t and 2 more'),
      );
    });

    test('looks no further than the value it finds', () {
      final values = CountedList(Letter.values);
      final read = JsonValues.list(JsonValues.enumeration(values));
      expect(Readings.of(read, ['a', 'b', 'a']), hasLength(3));
      expect(values.reads, 4);
    });
  });

  group('object', () {
    final entries = JsonValues.object((fields) => fields.json);

    test('hands the JSON object to the decoder', () {
      final json = <String, dynamic>{'a': 1};
      expect(Readings.of(entries, json), same(json));
    });

    test('accepts a map whose keys are all strings', () {
      expect(Readings.of(entries, <Object, Object>{'a': 1}), {'a': 1});
    });

    test('rejects a value that is not an object', () {
      for (final value in [
        [1],
        <Object, Object>{1: 'a'},
      ]) {
        expect(
          () => Readings.of(entries, value),
          mistyped('a JSON object'),
        );
      }
    });

    test('names the class whose own decoder refuses the values', () {
      final refusals = <String, Seat Function(JsonFields)>{
        'a failed cast': (fields) => Seat(fields.json['row'] as int, 'A'),
        'a failed parse': (fields) =>
            Seat(int.parse('${fields.json['row']}'), 'A'),
        'a refused argument': (fields) =>
            throw ArgumentError.value(fields.json['row'], 'row'),
      };
      for (final MapEntry(key: name, value: decode) in refusals.entries) {
        expect(
          () => Readings.of(JsonValues.object(decode), {'row': 'x'}),
          mistyped('a valid Seat'),
          reason: name,
        );
      }
    });

    test('is refused below the deepest level Ratel reads', () {
      late final JsonReader<Map<String, Object?>> node;
      Map<String, Object?>? decode(JsonFields fields) {
        fields.optional('child', node);
        fields.optional('children', JsonValues.list(node));
        return fields.hasErrors ? null : fields.json;
      }

      node = JsonValues.object(decode);

      Object? nested(int levels, Object? Function(Object? child) around) {
        Object? json = <String, Object?>{};
        for (var level = 0; level < levels; level++) {
          json = around(json);
        }
        return json;
      }

      Object? child(Object? json) => <String, Object?>{'child': json};
      Object? children(Object? json) => <String, Object?>{
            'children': [json],
          };
      final tooDeep = throwsA(isA<ValidationException>().having(
        (e) => '${e.errors.single.rule} ${e.errors.single.message}',
        'error',
        'depth must not be nested more than 500 levels deep',
      ));

      const deepest = FieldPath.maxDepth;
      expect(Readings.of(node, nested(deepest, child)), isNotNull);
      expect(Readings.of(node, nested(deepest ~/ 2, children)), isNotNull);
      for (final levels in [deepest + 1, deepest * 20]) {
        expect(() => Readings.of(node, nested(levels, child)), tooDeep);
        expect(() => Readings.of(node, nested(levels, children)), tooDeep);
      }
    });

    test('lets any other error through', () {
      for (final error in [
        StateError('broken'),
        const ValidationException([], 'Rows are closed'),
      ]) {
        expect(
          () => Readings.of(
            JsonValues.object<Seat>((fields) => throw error),
            {},
          ),
          throwsA(same(error)),
        );
      }
    });
  });

  group('list and set', () {
    test('read every item', () {
      final list = Readings.of(JsonValues.list(JsonValues.integer), [1, '2']);
      expect(list, allOf(isA<List<int>>(), [1, 2]));
      final set =
          Readings.of(JsonValues.set(JsonValues.string), ['a', 'b', 'a']);
      expect(set, allOf(isA<Set<String>>(), {'a', 'b'}));
    });

    test('reject a value that is not an array', () {
      for (final value in [
        {'a': 1},
        'a,b'
      ]) {
        expect(
          () => Readings.of(JsonValues.list(JsonValues.string), value),
          mistyped('a JSON array'),
        );
        expect(
          () => Readings.of(JsonValues.set(JsonValues.string), value),
          mistyped('a JSON array'),
        );
      }
    });

    test('report every bad item under its index', () {
      expect(
        () => Readings.of(
          JsonValues.list(JsonValues.integer),
          [1, 'x', 2, null],
        ),
        Rejections.all(const [
          FieldError(
            field: '[1]',
            rule: 'type',
            message: 'must be an integer',
          ),
          FieldError(field: '[3]', rule: 'required', message: 'is required'),
        ]),
      );
    });

    test('keep a null item when the type allows it', () {
      expect(
        Readings.of(JsonValues.listOfNullable(JsonValues.integer), [1, null]),
        [1, null],
      );
      expect(
        Readings.of(
          JsonValues.setOfNullable(JsonValues.integer),
          [null, 1, null],
        ),
        {null, 1},
      );
    });

    test('nest', () {
      final matrix = JsonValues.list(JsonValues.list(JsonValues.integer));
      expect(
          Readings.of(matrix, [
            [1],
            <Object?>[]
          ]),
          [
            [1],
            <int>[]
          ]);
      expect(
        () => Readings.of(matrix, [
          [1],
          [2, 'x'],
        ]),
        Rejections.only('type', 'must be an integer', field: '[1][1]'),
      );
    });

    test('stop after a bounded number of errors', () {
      final hostile = List.filled(FieldErrorLog.maxErrors * 3, 'x');
      expect(
        () => Readings.of(JsonValues.list(JsonValues.integer), hostile),
        throwsA(isA<ValidationException>().having(
          (e) => e.errors,
          'errors',
          hasLength(FieldErrorLog.maxErrors),
        )),
      );
    });
  });

  group('map', () {
    test('reads every value', () {
      final map = Readings.of(
        JsonValues.map(JsonValues.integer),
        {'a': 1, 'b': '2'},
      );
      expect(map, allOf(isA<Map<String, int>>(), {'a': 1, 'b': 2}));
    });

    test('rejects a value that is not an object', () {
      expect(
        () => Readings.of(JsonValues.map(JsonValues.integer), [1]),
        mistyped('a JSON object'),
      );
    });

    test('reports every bad value under its quoted key', () {
      expect(
        () => Readings.of(JsonValues.map(JsonValues.integer), {
          'en.US': 'x',
          'a "b"': null,
          'ok': 1,
        }),
        Rejections.all(const [
          FieldError(
            field: '["en.US"]',
            rule: 'type',
            message: 'must be an integer',
          ),
          FieldError(
            field: r'["a \"b\""]',
            rule: 'required',
            message: 'is required',
          ),
        ]),
      );
    });

    test('keeps a null value when the type allows it', () {
      expect(
        Readings.of(
          JsonValues.mapOfNullable(JsonValues.integer),
          {'a': null, 'b': 1},
        ),
        {'a': null, 'b': 1},
      );
    });
  });
}
