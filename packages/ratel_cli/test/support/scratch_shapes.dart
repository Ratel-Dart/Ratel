abstract final class ScratchShapes {
  static const app = {
    'lib/store_stub.dart': '''
class Store {
  String get name => 'stub';
}
''',
    'lib/store_io.dart': '''
class Store {
  String get name => 'io';
}
''',
    'lib/shapes.dart': '''
enum Order<T> {
  byId<int>('id'),
  byName<String>('name');

  const Order(this.column);

  final String column;
}

enum Mode { slow, fast }

class Base {
  Base({this.mode = Mode.fast});

  final Mode? mode;
}

mixin Logs {}

class Client = Base with Logs;

class Split {
  factory Split({int? parts}) = HalfSplit;

  Split._(this.parts);

  final int? parts;
}

class HalfSplit extends Split {
  HalfSplit({int? parts = 8}) : super._(parts);
}

typedef _Fetch = String Function(Uri url);

typedef _Id = String;

class Parcel {
  Parcel(
    this.fetch,
    this.ids, {
    this.order = Order.byId,
    this.tags,
    this.count,
  });

  final _Fetch fetch;
  final List<_Id> ids;
  final Order<int> order;
  final Set<_Id>? tags;
  final _Id Function(_Id id)? count;
}

abstract class Mailer {
  String get log;
}

class AuditLog {
  AuditLog(this.order);

  final Split order;

  String get name => 'audit';
}

class SmtpMailer implements Mailer {
  SmtpMailer(this.audit);

  final AuditLog audit;

  @override
  String get log => audit.name;
}

enum Unused { value }

abstract class Hidden {}
''',
    'lib/shapes_controller.dart': '''
import 'dart:io';
import 'dart:typed_data';

import 'package:ratel/ratel.dart';

import 'shapes.dart';
import 'store_stub.dart' if (dart.library.io) 'store_io.dart';

@Controller('/shapes')
class ShapesController {
  ShapesController(
    this.store,
    this.parcel,
    this.client,
    this.split,
    this.mailer, {
    this.buffer,
    this.status,
    this.unused = Unused.value,
    this.hidden,
  });

  final Store store;
  final Parcel parcel;
  final Client client;
  final Split split;
  final Mailer mailer;
  final BytesBuilder? buffer;
  final HttpStatus? status;
  final Unused unused;
  final Hidden? hidden;

  @Get('/')
  Future<String> name() async => store.name;
}
''',
    'lib/shapes_bindings.dart': '''
import 'package:ratel/ratel.dart';

import 'shapes.dart';

class ShapesBindings extends Bindings {
  @override
  void dependencies() {
    Injector()
      ..put<String Function(Uri)>(() => (url) => url.path)
      ..put(() => ['a', 'b'])
      ..put(() => {'c'})
      ..put<Mailer>(() => SmtpMailer(Injector().get()));
  }
}
''',
    'bin/server.dart': '''
void main() {}
''',
    'tool/probe.dart': '''
import 'dart:convert';

import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';
import 'package:shapes/shapes_bindings.dart';
import 'package:shapes/shapes_controller.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  RatelRuntime.install(RatelAppManifest.manifest);
  ShapesBindings().dependencies();
  final shapes = Injector().get<ShapesController>();
  print(jsonEncode({
    'store': shapes.store.name,
    'fetched': shapes.parcel.fetch(Uri(path: 'here')),
    'ids': shapes.parcel.ids,
    'order': shapes.parcel.order.column,
    'tags': [...?shapes.parcel.tags],
    'count': '\${shapes.parcel.count}',
    'mode': shapes.client.mode?.name,
    'parts': shapes.split.parts,
    'log': shapes.mailer.log,
    'buffer': '\${shapes.buffer}',
    'hidden': '\${shapes.hidden}',
  }));
}
''',
  };
}
