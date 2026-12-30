import 'package:ratel/ratel.dart';

import 'storage.dart';

final class NotesBindings extends Bindings {
  NotesBindings(this.storage);

  final Storage storage;

  @override
  void dependencies() => Injector().put<Storage>(() => storage);
}
