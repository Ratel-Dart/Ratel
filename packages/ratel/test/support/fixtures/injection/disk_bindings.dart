import 'package:ratel/ratel.dart';

import 'disk_storage.dart';

final class DiskBindings extends Bindings {
  DiskBindings(this.name);

  final String name;

  @override
  void dependencies() => Injector().put(() => DiskStorage(name));
}
