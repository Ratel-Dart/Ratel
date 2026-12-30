import 'storage.dart';

final class DiskStorage implements Storage {
  DiskStorage(this.name);

  @override
  final String name;
}
