import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  test('refuses an empty string and one of white space only', () {
    const constraint = NotBlank();
    for (final value in ['', ' ', '\t\n']) {
      expect(constraint.isValid(value), isFalse, reason: '"$value"');
    }
    expect(constraint.isValid(' a '), isTrue);
  });

  test('names its rule and explains it', () {
    expect(const NotBlank().rule, 'notBlank');
    expect(const NotBlank().defaultMessage, 'must not be blank');
    expect(const NotBlank(message: 'fill me in').message, 'fill me in');
  });
}
