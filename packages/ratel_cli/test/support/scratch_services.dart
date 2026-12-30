abstract final class ScratchServices {
  static const storage = {
    'lib/storage.dart': '''
abstract class RatelDriver {
  String get name;
}

class MemoryDriver implements RatelDriver {
  MemoryDriver(this.name);

  @override
  final String name;
}

abstract class RatelRepository<T extends Object, ID extends Object> {
  RatelRepository(this.driver);

  final RatelDriver driver;
}
''',
  };

  static const users = {
    'lib/user.dart': '''
class User {
  const User(this.id);

  final int id;
}
''',
    'lib/user_repository.dart': '''
import 'package:storage/storage.dart';

import 'user.dart';

final class UserRepository extends RatelRepository<User, int> {
  UserRepository(super.driver);
}
''',
    'lib/clock.dart': '''
class Clock {
  const Clock();
}
''',
    'lib/user_service.dart': '''
import 'clock.dart';
import 'user_repository.dart';

final class UserService {
  const UserService(this.users, {this.clock = const Clock()});

  final UserRepository users;
  final Clock clock;
}
''',
    'lib/user_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'user_service.dart';

@Controller('/users')
class UserController {
  UserController(this.service);

  final UserService service;

  @Get('/driver')
  Future<String> driver() async => service.users.driver.name;
}
''',
    'lib/app_bindings.dart': '''
import 'package:ratel/ratel.dart';
import 'package:storage/storage.dart';

final class AppBindings extends Bindings {
  AppBindings(this.driver);

  final RatelDriver driver;

  @override
  void dependencies() => Injector().put<RatelDriver>(() => driver);
}
''',
    'bin/server.dart': '''
void main() {}
''',
  };

  static const usersManifest = r'''
import 'package:ratel/runtime.dart' as r;
import 'package:storage/storage.dart' as i5;
import 'package:users/clock.dart' as i4;
import 'package:users/user_controller.dart' as i1;
import 'package:users/user_repository.dart' as i3;
import 'package:users/user_service.dart' as i2;

abstract final class RatelAppManifest {
  static const r.RatelManifest manifest = r.RatelManifest(
    controllers: [
      r.ControllerDefinition<i1.UserController>(
        routes: [
          r.RouteDefinition<i1.UserController>(
            method: 'GET',
            path: '/users/driver',
            invoke: _userControllerDriver,
          ),
        ],
      ),
    ],
    jsonCodecs: [
    ],
    providers: [
      r.ProviderDefinition<i1.UserController>(
        create: _createUserController,
        dependencies: [
          r.DependencyDefinition<i2.UserService>(),
        ],
      ),
      r.ProviderDefinition<i2.UserService>(
        create: _createUserService,
        dependencies: [
          r.DependencyDefinition<i3.UserRepository>(),
          r.DependencyDefinition<i4.Clock>(defaultValue: i4.Clock()),
        ],
      ),
      r.ProviderDefinition<i3.UserRepository>(
        create: _createUserRepository,
        dependencies: [
          r.DependencyDefinition<i5.RatelDriver>(),
        ],
      ),
    ],
  );

  static Object? _userControllerDriver(
    i1.UserController controller,
    List<Object?> arguments,
  ) =>
      controller.driver();

  static i1.UserController _createUserController(List<Object?> arguments) =>
      i1.UserController(arguments[0] as i2.UserService);

  static i2.UserService _createUserService(List<Object?> arguments) =>
      i2.UserService(
        arguments[0] as i3.UserRepository,
        clock: arguments[1] as i4.Clock,
      );

  static i3.UserRepository _createUserRepository(List<Object?> arguments) =>
      i3.UserRepository(arguments[0] as i5.RatelDriver);
}
''';

  static const workshop = {
    'lib/parts.dart': r'''
import 'package:storage/storage.dart';

class Retry {
  const Retry(this.attempts);

  final int attempts;
}

class Backoff {
  Backoff() : delay = 1;

  const Backoff._(this.delay);

  static const slow = Backoff._(100);

  final int delay;
}

class Audit {
  static int built = 0;

  Audit() {
    built++;
  }
}

class Mailer(final Audit audit, {final String sender = 'noreply'});

class Cache {
  factory Cache(Audit audit) => Cache._(audit);

  Cache._(this.audit);

  final Audit audit;
}

class Service {
  Service(this.audit, {this.retry = const Retry(5)});

  final Audit audit;
  final Retry retry;
}

class _Hidden {}

class Tools extends Service {
  Tools(
    super.audit,
    this.driver,
    _Hidden? unseen, {
    super.retry,
    required this.mailer,
    required this.cache,
    required this.spare,
    this.backoff = Backoff.slow,
    this.callback,
    this.anything,
    this.tag,
    this.names = const ['a'],
    this.id = const ToolId(4),
    this.label = const Label(ToolId(6)),
    this.convert = _same,
    _Hidden? hidden,
  }) : isEmpty = unseen == null && hidden == null;

  final RatelDriver driver;
  final Mailer mailer;
  final Cache? cache;
  final Tool? spare;
  final Backoff backoff;
  final void Function()? callback;
  final dynamic anything;
  final Object? tag;
  final List<String> names;
  final ToolId id;
  final Label label;
  final T Function<T>(T value) convert;
  final bool isEmpty;

  static T _same<T>(T value) => value;
}

class Bench {
  Bench([this.backoff = Backoff.slow, this.audit]);

  final Backoff backoff;
  final Audit? audit;
}

class Ping {
  Ping(this.pong);

  final Pong pong;
}

class Pong {
  Pong({this.ping});

  final Ping? ping;
}

abstract class Tool {}

extension type const ToolId(int value) {}

class Label {
  const Label(this.id);

  final ToolId id;
}
''',
    'lib/workshop_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'parts.dart';

@Controller('/workshop')
class WorkshopController {
  WorkshopController(this.tools, {required this.audit, required this.ping});

  final Tools tools;
  final Audit audit;
  final Ping ping;

  @Get('/')
  Future<int> attempts() async => tools.retry.attempts;
}
''',
    'lib/bench_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'parts.dart';
import 'plain_controller.dart';

@Controller('/bench')
class BenchController {
  BenchController(this.bench, this.plain, [this.size = 2, this.auditor]);

  final Bench bench;
  final PlainController plain;
  final int size;
  final Audit? auditor;

  @Get('/')
  Future<int> delay() async => bench.backoff.delay;
}
''',
    'lib/plain_controller.dart': '''
import 'package:ratel/ratel.dart';

@Controller('/plain')
class PlainController {
  @Get('/')
  Future<String> hello() async => 'hello';
}
''',
    'bin/server.dart': '''
void main() {}
''',
    'tool/probe.dart': r'''
import 'dart:convert';

import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:storage/storage.dart';
import 'package:workshop/bench_controller.dart';
import 'package:workshop/parts.dart';
import 'package:workshop/plain_controller.dart';
import 'package:workshop/workshop_controller.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  RatelRuntime.install(RatelAppManifest.manifest);
  final injector = Injector()..put(() => MemoryDriver('memory'));
  final workshop = injector.get<WorkshopController>();
  final tools = workshop.tools;
  final bench = injector.get<BenchController>();
  final before = {
    'driver': tools.driver.name,
    'audits': Audit.built,
    'shared': identical(tools.audit, workshop.audit) &&
        identical(tools.mailer.audit, tools.audit) &&
        identical(tools.cache?.audit, tools.audit) &&
        identical(tools.audit, injector.get<Audit>()),
    'retry': tools.retry.attempts,
    'sender': tools.mailer.sender,
    'spare': '${tools.spare}',
    'backoff': tools.backoff.delay,
    'callback': '${tools.callback}',
    'anything': '${tools.anything}',
    'tag': '${tools.tag}',
    'names': tools.names,
    'id': [tools.id.value, tools.label.id.value],
    'converted': tools.convert(7),
    'isEmpty': tools.isEmpty,
    'pong': '${workshop.ping.pong.ping}',
    'bench': [bench.backoff.delay, bench.audit == null, bench.size],
    'plain': identical(bench.plain, injector.get<PlainController>()),
    'auditor': '${bench.auditor}',
  };
  final other = Injector.scoped()
    ..put(() => MemoryDriver('memory'))
    ..put(Audit.new)
    ..put(() => const Retry(9))
    ..put<Backoff>(() => Backoff())
    ..put<int>(() => 11)
    ..put<List<String>>(() => ['b']);
  final after = other.get<WorkshopController>().tools;
  print(jsonEncode({
    'before': before,
    'after': {
      'retry': after.retry.attempts,
      'backoff': after.backoff.delay,
      'names': after.names,
      'size': other.get<BenchController>().size,
      'audits': Audit.built,
      'auditor': identical(other.get<BenchController>().auditor, after.audit),
    },
  }));
}

extension on BenchController {
  Backoff get backoff => bench.backoff;
  Audit? get audit => bench.audit;
}
''',
  };
}
