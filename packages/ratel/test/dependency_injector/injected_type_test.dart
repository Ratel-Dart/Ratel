import 'package:ratel/src/dependency_injector/injected_type.dart';
import 'package:test/test.dart';

import '../support/fixtures/injection/memory_storage.dart';
import '../support/fixtures/injection/storage.dart';

void main() {
  test('a type and its nullable form are the same type to inject', () {
    expect(InjectedType<Storage?>(), InjectedType<Storage>());
    expect(
      InjectedType<Storage?>().hashCode,
      InjectedType<Storage>().hashCode,
    );
    expect(InjectedType<Storage>(), isNot(InjectedType<MemoryStorage>()));
    expect(
        InjectedType<List<Storage?>>(), isNot(InjectedType<List<Storage>>()));
  });

  test('accepts its subtypes, nullable or not', () {
    final storage = InjectedType<Storage>();
    expect(storage.accepts(InjectedType<MemoryStorage>()), isTrue);
    expect(storage.accepts(InjectedType<MemoryStorage?>()), isTrue);
    expect(
      InjectedType<Storage?>().accepts(InjectedType<MemoryStorage>()),
      isTrue,
    );
    expect(storage.accepts(InjectedType<String>()), isFalse);
    expect(InjectedType<MemoryStorage>().accepts(storage), isFalse);
  });

  test('a type that accepts everything only accepts itself', () {
    for (final type in [
      InjectedType<Object>(),
      InjectedType<Object?>(),
      InjectedType<dynamic>(),
    ]) {
      expect(type.accepts(type), isTrue, reason: '$type');
      expect(type.accepts(InjectedType<Storage>()), isFalse, reason: '$type');
    }
  });

  test('is named without the question mark', () {
    expect('${InjectedType<Storage?>()}', 'Storage');
    expect('${InjectedType<Map<String, Storage?>>()}', 'Map<String, Storage?>');
    expect('${InjectedType<String? Function()>()}', '() => String?');
    expect('${InjectedType<(int, String)?>()}', '(int, String)');
  });
}
