abstract final class ScratchObstacles {
  static const remote = {
    'lib/remote.dart': '''
class RemoteClient {
  RemoteClient();
}
''',
  };

  static const app = {
    'lib/things.dart': '''
import 'package:remote/remote.dart';

abstract class Contract {}

sealed class Shape {}

enum Mode { on, off }

mixin Tracked {}

class Box<T> {
  Box();
}

class Named {
  Named.of();

  Named._();
}

class _Secret {
  _Secret();
}

class Keeper {
  Keeper(this._secret);

  final _Secret _secret;

  @override
  String toString() => '\$_secret';
}

class Records {
  Records(this.pair, {required this.convert});

  final (int, _Secret) pair;
  final T Function<T>(T value) convert;
}

class Everything {
  Everything(
    this.contract,
    this.shape,
    this.mode,
    this.tracked,
    this.box,
    this.named,
    this.keeper,
    this.records,
    this.remote,
    this.started,
    this.names,
    this.pair,
    this.callback,
  );

  final Contract contract;
  final Shape shape;
  final Mode mode;
  final Tracked tracked;
  final Box<int> box;
  final Named named;
  final Keeper keeper;
  final Records records;
  final RemoteClient remote;
  final DateTime started;
  final List<Contract> names;
  final (int, String) pair;
  final void Function() callback;
}
''',
    'lib/things_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'things.dart';

@Controller('/things')
class ThingsController {
  ThingsController.named(this.everything);

  final Everything everything;

  @Get('/')
  Future<String> list() async => '';
}
''',
    'bin/local.dart': '''
class Local {}
''',
    'bin/server_controller.dart': '''
import 'package:obstacles/things.dart';
import 'package:ratel/ratel.dart';

import 'local.dart';

@Controller('/server')
class ServerController {
  ServerController(this.everything, this.local);

  final Everything everything;
  final Local local;

  @Get('/')
  Future<String> list() async => '';
}
''',
    'bin/server.dart': '''
import 'package:ratel/ratel.dart';

Future<void> main() async {
  final server = RatelServer(port: 0, logToConsole: false);
  try {
    await server.startServer();
  } on StateError catch (error) {
    print(error.message);
  }
}
''',
  };
}
