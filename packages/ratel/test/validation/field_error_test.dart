import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  FieldError error({String rule = 'min'}) =>
      FieldError(field: 'age', rule: rule, message: 'must be at least 18');

  test('compares by value', () {
    expect(error(), error());
    expect(error().hashCode, error().hashCode);
    expect(error(), isNot(error(rule: 'max')));
  });

  test('converts to JSON', () {
    expect(error().toJson(), {
      'field': 'age',
      'rule': 'min',
      'message': 'must be at least 18',
    });
  });

  test('reads as a sentence', () {
    expect('${error()}', 'age must be at least 18');
    expect(
      '${const FieldError(field: '', rule: 'type', message: 'must be a string')}',
      'must be a string',
    );
  });
}
