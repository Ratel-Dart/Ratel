import 'package:ratel/src/validation/unset_member.dart';
import 'package:test/test.dart';

import '../support/fixtures/models/draft.dart';

void main() {
  Object thrownBy(Object? Function() read) {
    try {
      read();
    } catch (error) {
      return error;
    }
    throw StateError('Nothing was thrown.');
  }

  test('recognises a late field that was never set', () {
    final draft = Draft();
    expect(UnsetMember.isCausedBy(thrownBy(() => draft.title)), isTrue);
    expect(UnsetMember.isCausedBy(thrownBy(() => draft.number)), isTrue);
  });

  test('leaves every other error alone', () {
    final draft = Draft();
    for (final read in <Object? Function()>[
      () => draft.reviewer,
      () => int.parse('x'),
      () => throw 'LateInitializationError',
      () => throw StateError('broken'),
    ]) {
      expect(UnsetMember.isCausedBy(thrownBy(read)), isFalse);
    }
  });
}
