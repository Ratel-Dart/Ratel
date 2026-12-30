import 'package:ratel/ratel.dart';

import 'disk_bindings.dart';
import 'memory_storage.dart';

final class NestedBindings extends Bindings {
  late final RatelServer inner;

  @override
  void dependencies() {
    inner = RatelServer(
      port: 0,
      bindings: DiskBindings('inner'),
      registry: RatelRegistry(),
    );
    Injector().put(() => MemoryStorage('outer'));
  }
}
