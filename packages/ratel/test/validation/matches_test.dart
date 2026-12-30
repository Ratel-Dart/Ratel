import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  test('needs the whole value to match', () {
    const constraint = Matches('[a-z]{2}');
    expect(constraint.isValid('pt'), isTrue);
    expect(constraint.isValid('pt-BR'), isFalse);
    expect(constraint.isValid('xpt'), isFalse);
  });

  test('covers every branch of an alternation', () {
    const constraint = Matches('a|ab');
    expect(constraint.isValid('ab'), isTrue);
    expect(constraint.isValid('abc'), isFalse);
  });

  test('accepts a pattern with its own anchors', () {
    const constraint = Matches(r'^\d{3}$');
    expect(constraint.isValid('123'), isTrue);
    expect(constraint.isValid('1234'), isFalse);
  });

  test('matches by code point, so scripts and emoji work', () {
    const letters = Matches(r'[\p{L} ]+');
    expect(letters.isValid('José'), isTrue);
    expect(letters.isValid('R2-D2'), isFalse);
    expect(const Matches('.').isValid('😀'), isTrue);
  });

  test('explains the pattern', () {
    expect(const Matches('[a-z]+').rule, 'matches');
    expect(const Matches('[a-z]+').defaultMessage, 'must match [a-z]+');
  });
}
