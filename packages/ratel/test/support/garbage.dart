import 'dart:typed_data';

abstract final class Garbage {
  static const _rounds = 400;

  static Future<bool> collectUntil(bool Function() isDone) async {
    for (var round = 0; round < _rounds && !isDone(); round++) {
      Uint8List(8 << 20);
      List.filled(200000, round);
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    return isDone();
  }
}
