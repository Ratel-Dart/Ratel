import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  test('accepts the limit and anything above it', () {
    expect(const Min(18).isValid(18), isTrue);
    expect(const Min(18).isValid(18.5), isTrue);
    expect(const Min(18).isValid(17.9), isFalse);
    expect(const Min(18).isValid(double.nan), isFalse);
  });

  test('explains the limit', () {
    expect(const Min(18).rule, 'min');
    expect(const Min(18).defaultMessage, 'must be at least 18');
    expect(const Min(0.5).defaultMessage, 'must be at least 0.5');
  });
}
