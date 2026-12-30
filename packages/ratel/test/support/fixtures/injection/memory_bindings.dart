import 'package:ratel/ratel.dart';

import 'memory_storage.dart';

final class MemoryBindings extends Bindings {
  MemoryBindings(this.name);

  final String name;

  @override
  void dependencies() => Injector().put(() => MemoryStorage(name));
}
