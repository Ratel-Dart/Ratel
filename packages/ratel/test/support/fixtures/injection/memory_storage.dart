import 'storage.dart';

final class MemoryStorage implements Storage {
  MemoryStorage(this.name);

  @override
  final String name;
}
