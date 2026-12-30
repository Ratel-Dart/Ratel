import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

void main() {
  test('measures a string, a list, a set, an iterable and a map', () {
    const constraint = Size(min: 2, max: 3);
    final sized = <Object Function(int)>[
      (size) => 'x' * size,
      (size) => List.filled(size, 0),
      (size) => {for (var i = 0; i < size; i++) i},
      (size) => Iterable<int>.generate(size),
      (size) => {for (var i = 0; i < size; i++) '$i': i},
    ];
    for (final build in sized) {
      expect(
        [for (var size = 1; size <= 4; size++) constraint.isValid(build(size))],
        [false, true, true, false],
        reason: '${build(1).runtimeType}',
      );
    }
  });

  test('leaves the open end unlimited', () {
    expect(const Size(min: 1).isValid('x' * 1000), isTrue);
    expect(const Size(max: 1).isValid(''), isTrue);
  });

  test('refuses a value without a size', () {
    expect(() => const Size(max: 1).isValid(3), throwsArgumentError);
  });

  test('words its message after the limits it has', () {
    expect(const Size(min: 2).defaultMessage, 'size must be at least 2');
    expect(const Size(max: 80).defaultMessage, 'size must be at most 80');
    expect(
      const Size(min: 2, max: 80).defaultMessage,
      'size must be between 2 and 80',
    );
  });
}
