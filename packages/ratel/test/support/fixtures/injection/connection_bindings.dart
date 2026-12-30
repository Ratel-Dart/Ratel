import 'package:ratel/ratel.dart';

import 'connection.dart';

final class ConnectionBindings extends Bindings {
  @override
  void dependencies() => Injector().put<Connection>(Connection.new);
}
