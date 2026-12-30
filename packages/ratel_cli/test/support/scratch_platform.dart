import 'dart:io';

import 'package:path/path.dart' as p;

abstract final class ScratchPlatform {
  static String expected({required bool isNative}) {
    final flags = '{"release":$isNative,"mode":"${isNative ? 'prod' : 'dev'}",'
        '"mirrors":${!isNative},"io":true,"known":true}';
    return '{"store":"io","injected":$flags,"real":$flags}';
  }

  static void writeInto(Directory app) {
    for (final MapEntry(key: path, value: contents) in _files.entries) {
      File(p.join(app.path, path))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(contents);
    }
  }

  static const _files = {
    'lib/platform/store_stub.dart': '''
class Store {
  String get name => 'stub';
}
''',
    'lib/platform/store_io.dart': '''
class Store {
  String get name => 'io';
}
''',
    'lib/platform/flags.dart': '''
class Flags {
  const Flags({
    this.release = _release,
    this.mode = _release ? 'prod' : 'dev',
    this.mirrors = const bool.fromEnvironment('dart.library.mirrors'),
    this.io = const bool.fromEnvironment('dart.library.io'),
    this.known = const bool.hasEnvironment('dart.vm.product'),
  });

  static const _release = bool.fromEnvironment('dart.vm.product');

  final bool release;
  final String mode;
  final bool mirrors;
  final bool io;
  final bool known;

  Map<String, Object> get values => {
        'release': release,
        'mode': mode,
        'mirrors': mirrors,
        'io': io,
        'known': known,
      };
}
''',
    'lib/platform/platform_controller.dart': '''
import 'dart:io';
import 'dart:typed_data';

import 'package:ratel/ratel.dart';

import 'flags.dart';
import 'store_stub.dart' if (dart.library.io) 'store_io.dart';

@Controller('/platform')
class PlatformController {
  PlatformController(this.store, this.flags, {this.buffer, this.status});

  final Store store;
  final Flags flags;
  final BytesBuilder? buffer;
  final HttpStatus? status;

  @Get('/')
  Future<Response> show() async => Response.json(
        data: {
          'store': store.name,
          'injected': flags.values,
          'real': const Flags().values,
        },
      );
}
''',
  };
}
