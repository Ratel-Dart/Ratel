import 'package:ratel/ratel.dart';

import 'memory_storage.dart';

final class FailingBindings extends Bindings {
  @override
  void dependencies() {
    Injector().put(() => MemoryStorage('half'));
    throw StateError('no environment');
  }
}
