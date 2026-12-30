import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  const constraint = Email();

  test('accepts ordinary addresses', () {
    for (final value in [
      'ada@example.com',
      'ada.lovelace+news@mail.example.co.uk',
      "o'hara_1@x-y.dev",
      'root@localhost',
      '${'a' * 64}@example.com',
    ]) {
      expect(constraint.isValid(value), isTrue, reason: value);
    }
  });

  test('refuses anything else', () {
    for (final value in [
      '',
      'ada',
      '@example.com',
      'ada@',
      'ada@example..com',
      'ada@-example.com',
      'ada@example-.com',
      'ada@exa mple.com',
      'ada lovelace@example.com',
      'ada@b@example.com',
      'ada@example.com\n',
      '${'a' * 65}@example.com',
      'ada@${'a' * 64}.com',
      'ada@${List.filled(60, 'abcd').join('.')}',
    ]) {
      expect(constraint.isValid(value), isFalse, reason: value);
    }
  });

  test('answers hostile input right away', () {
    final watch = Stopwatch()..start();
    for (final value in [
      '${'a' * 1000000}@',
      '${'a.' * 500000}@x',
      'a@${'a-' * 500000}',
      '@' * 1000000,
    ]) {
      expect(constraint.isValid(value), isFalse);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test('names its rule and explains it', () {
    expect(constraint.rule, 'email');
    expect(constraint.defaultMessage, 'must be a valid email address');
  });
}
