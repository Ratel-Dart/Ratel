import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  test('accepts the limit and anything below it', () {
    expect(const Max(100).isValid(100), isTrue);
    expect(const Max(100).isValid(-1), isTrue);
    expect(const Max(100).isValid(100.1), isFalse);
    expect(const Max(100).isValid(double.nan), isFalse);
  });

  test('explains the limit', () {
    expect(const Max(100).rule, 'max');
    expect(const Max(100).defaultMessage, 'must be at most 100');
  });
}
