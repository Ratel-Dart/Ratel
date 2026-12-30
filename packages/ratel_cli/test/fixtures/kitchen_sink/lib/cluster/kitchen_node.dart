import 'dart:async';
import 'dart:io';

import 'package:ratel/ratel.dart';

import '../kitchen_bindings.dart';

abstract final class KitchenNode {
  static void start(List<String> args) => unawaited(_serve());

  static Future<void> _serve() async {
    final server = RatelServer(
      port: 0,
      jwtKey: 'kitchen-secret',
      bindings: KitchenBindings(),
    );
    await server.startServer();
    stdout.writeln('listening ${server.boundPort}');
  }
}
