abstract final class ScratchConstraints {
  static const guarded = {
    'lib/constraints/edge.dart': '''
enum Edge { open, closed }
''',
    'lib/constraints/window.dart': '''
import 'edge.dart';

class Window {
  const Window(this.from, this.to, {this.edge = Edge.closed});

  final num from;
  final num to;
  final Edge edge;
}
''',
    'lib/constraints/within.dart': r'''
import 'package:ratel/ratel.dart';

import 'edge.dart';
import 'window.dart';

class Within extends Constraint<num> {
  const Within.window(this.window, {super.message});

  final Window window;

  @override
  String get rule => 'within';

  @override
  String get defaultMessage => 'must be within ${window.from}..${window.to}';

  @override
  bool isValid(num value) => window.edge == Edge.closed
      ? value >= window.from && value <= window.to
      : value > window.from && value < window.to;
}
''',
    'lib/constraints/one_of.dart': r'''
import 'package:ratel/ratel.dart';

class OneOf<T extends Object> extends Constraint<T> {
  const OneOf(this.values, {super.message});

  final List<T> values;

  @override
  String get rule => 'oneOf';

  @override
  String get defaultMessage => 'must be one of ${values.join(', ')}';

  @override
  bool isValid(T value) => values.contains(value);
}
''',
    'lib/constraints/limits.dart': '''
import 'package:ratel/ratel.dart';

abstract final class Limits {
  static const adult = Min(18, message: 'must be an adult');
}
''',
    'lib/models/person.dart': '''
import 'package:ratel/ratel.dart';

import '../constraints/limits.dart';

class Person(@NotBlank() final String name, {@Limits.adult final int? age});
''',
    'lib/models/employee.dart': '''
import 'package:ratel/ratel.dart';

import 'person.dart';
import 'reachable.dart';

class Employee extends Person implements Reachable {
  Employee(super.name, this.badge, {super.age, this.email = 'a@b.c'});

  @Matches(r'E-\\d+')
  final String badge;
  @override
  final String email;
}
''',
    'lib/models/audited.dart': '''
import 'package:ratel/ratel.dart';

import '../constraints/one_of.dart';

class Audited {
  Audited({@NotBlank() required this.source, required this.region});

  final String source;
  @OneOf(['eu', 'us'])
  final String region;
}
''',
    'lib/models/rate.dart': '''
class Rate {
  const Rate(this.percent);

  final int percent;
}
''',
    'lib/models/order.dart': r'''
import 'package:ratel/ratel.dart';

import '../constraints/edge.dart';
import '../constraints/window.dart';
import '../constraints/within.dart';
import 'audited.dart';
import 'person.dart';
import 'rate.dart';

class Order extends Audited {
  Order({
    required super.source,
    required super.region,
    @Size(min: 1) required this.lines,
    this.priority = 3,
    this.rate = const Rate(2),
    this.names = const {'a'},
    this.limit = 10,
    Object? r,
    this.value = 'v',
  }) : r = r ?? 'none';

  @Size(min: 1)
  final List<Person> lines;
  @Within.window(Window(1, 5, edge: Edge.open))
  final int priority;
  final Rate rate;
  @Size(max: 2)
  final Iterable<String> names;
  @Max(50)
  final int? limit;
  final Object r;
  final String value;
  @NotBlank()
  String note = '';
  @Size(min: 2)
  late String token;
}
''',
    'lib/models/labelled.dart': '''
import 'package:ratel/ratel.dart';

class Labelled<T> {
  Labelled(this.label, this.items);

  @NotBlank()
  final T label;
  @Size(max: 1)
  final List<T> items;
}
''',
    'lib/models/imported.dart': '''
import 'package:ratel/ratel.dart';

import '../constraints/limits.dart';

class Imported {
  factory Imported({
    @NotBlank() required String firstName,
    @Limits.adult int? years,
  }) =>
      Imported._(firstName, years);

  Imported._(this._firstName, this.years);

  factory Imported.fromJson(Map<String, dynamic> json) => Imported(
        firstName: json['first_name'] as String,
        years: int.parse(json['years'] as String),
      );

  final String _firstName;
  final int? years;

  String get firstName => _firstName;

  @Size(max: 9)
  String get shout => _firstName.toUpperCase();
}
''',
    'lib/models/reachable.dart': '''
import 'package:ratel/ratel.dart';

abstract interface class Reachable {
  @Email()
  String get email;
}
''',
    'lib/models/parcel.dart': '''
import 'imported.dart';

class Parcel {
  Parcel(this.owner, this.count);

  final Imported owner;
  final int count;
}
''',
    'lib/orders_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'constraints/one_of.dart';
import 'models/employee.dart';
import 'models/labelled.dart';
import 'models/order.dart';
import 'models/parcel.dart';

@Controller('/orders')
class OrdersController {
  @Post('/')
  Future<Response> create(
    @Body() Order order,
    @Param() @OneOf<int>([1, 2]) int? page,
  ) async =>
      Response.json();

  @Post('/employees')
  Future<Response> hire(@Body() Employee employee) async => Response.json();

  @Post('/labels')
  Future<Response> label(@Body() Labelled<String> labelled) async =>
      Response.json();

  @Post('/parcels')
  Future<Response> parcel(@Body() Parcel parcel) async => Response.json();
}
''',
    'bin/probe.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:guarded/models/employee.dart';
import 'package:guarded/models/labelled.dart';
import 'package:guarded/models/order.dart';
import 'package:guarded/models/parcel.dart';
import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  const manifest = RatelAppManifest.manifest;
  final codecs = JsonCodecs(manifest.jsonCodecs);

  Object? decode(Type type, Map<String, Object?> json) {
    try {
      final report = FieldReport();
      final value = codecs.forType(type)!.decode!(JsonFields(json, report));
      report.verify();
      return '${value.runtimeType}';
    } on ValidationException catch (failure) {
      return ['${type}', for (final error in failure.errors) '$error'];
    }
  }

  const order = {
    'source': 'web',
    'region': 'eu',
    'lines': [
      {'name': 'Ada'},
    ],
    'note': 'n',
    'token': 'tok',
  };

  stdout.writeln(jsonEncode({
    'order': decode(Order, order),
    'badOrder': decode(Order, {
      'source': ' ',
      'region': 'mars',
      'lines': [
        {'name': '', 'age': 3},
        {'age': 'x'},
      ],
      'priority': 5,
      'names': ['a', 'b', 'c'],
      'limit': 51,
      'note': '',
      'token': 't',
    }),
    'crowdedOrder': decode(Order, {
      ...order,
      'lines': <Object?>[],
      'names': ['a', 'b', 3],
    }),
    'emptyOrder': decode(Order, {}),
    'defaultedNote': decode(Order, {...order}..remove('note')),
    'nullNote': decode(Order, {...order, 'note': null}),
    'employee': decode(Employee, {'name': 'Ada', 'badge': 'E-1'}),
    'badEmployee': decode(Employee, {
      'name': '',
      'badge': 'x',
      'age': 1,
      'email': 'nobody',
    }),
    'badLabel': decode(Labelled<String>, {
      'label': '',
      'items': ['a', 'b'],
    }),
    'parcel': decode(Parcel, {
      'owner': {'first_name': 'Ada', 'years': '30'},
      'count': 1,
    }),
    'badParcel': decode(Parcel, {
      'owner': {'first_name': '', 'years': '3'},
      'count': 'x',
    }),
    'castParcel': decode(Parcel, {
      'owner': {'first_name': 1, 'years': '3'},
    }),
    'parsedParcel': decode(Parcel, {
      'owner': {'first_name': 'Ada', 'years': 'old'},
      'count': 1,
    }),
    'parameter': [
      for (final parameter
          in manifest.controllers.single.routes.first.parameters)
        '${parameter.name}: ${parameter.constraints.map((c) => c.defaultMessage).join(', ')}',
    ],
  }));
}
''',
  };

  static const misused = {
    'lib/constraints/check.dart': '''
import 'package:ratel/ratel.dart';

class Check extends Constraint<int> {
  const Check(this.test);

  final bool Function(int) test;

  static bool even(int value) => value.isEven;

  @override
  String get rule => 'check';

  @override
  String get defaultMessage => 'must pass';

  @override
  bool isValid(int value) => test(value);
}
''',
    'lib/constraints/anything.dart': '''
import 'package:ratel/ratel.dart';

class Anything extends Constraint {
  const Anything();

  @override
  String get rule => 'anything';

  @override
  String get defaultMessage => 'must be anything';

  @override
  bool isValid(Object value) => true;
}
''',
    'lib/models/profile.dart': '''
import 'package:ratel/ratel.dart';

import '../constraints/anything.dart';

class Profile {
  Profile({
    required this.age,
    required this.name,
    required this.count,
    required this.tags,
    required this.extra,
    required this.free,
    @Min(1) required this.joined,
  });

  @Email()
  final int? age;
  @Min(1)
  final String name;
  @Size(max: 3)
  final int count;
  @NotBlank()
  final List<String> tags;
  @NotBlank()
  final dynamic extra;
  @Anything()
  final dynamic free;
  final DateTime joined;
}
''',
    'lib/models/limits.dart': r'''
import 'package:ratel/ratel.dart';

class Limits {
  Limits(
    this.crossed,
    this.below,
    this.above,
    this.pattern,
    this.escape,
    this.fine,
  );

  @Size(min: 5, max: 2)
  final String crossed;
  @Size(min: -1)
  final String below;
  @Size(max: -1)
  final List<int> above;
  @Matches('(')
  final String pattern;
  @Matches(r'\d+\-\d+')
  final String escape;
  @Size(min: 2, max: 2)
  @Matches('[a-z]+')
  final String fine;
}
''',
    'lib/models/hidden.dart': '''
import 'package:ratel/ratel.dart';

import '../constraints/check.dart';

class Hidden {
  Hidden(this.private, this.tested, this.grade);

  @_Private()
  final String private;
  @Check(Check.even)
  final int tested;
  @OfKind.secret
  final String grade;
}

enum Kind { shown, _hidden }

class OfKind extends NotBlankLike {
  const OfKind(this.kind);

  static const secret = OfKind(Kind._hidden);

  final Kind kind;
}

class _Private extends NotBlankLike {
  const _Private();
}

abstract class NotBlankLike extends Constraint<String> {
  const NotBlankLike();

  @override
  String get rule => 'private';

  @override
  String get defaultMessage => 'must be private';

  @override
  bool isValid(String value) => true;
}
''',
    'lib/models/stray.dart': '''
import 'package:ratel/ratel.dart';

import '../constraints/anything.dart';

@Anything()
class Stray {
  Stray(this.id);

  final int id;
  @NotBlank()
  final String _secret = 's';
  @NotBlank()
  static String shared = 's';
  @NotBlank()
  final String fixed = 'f';

  @Max(3)
  int get total => id + _secret.length;
}
''',
    'lib/models/box.dart': '''
import 'package:ratel/ratel.dart';

class Box<T> {
  Box(this.value);

  @NotBlank()
  final T value;
}
''',
    'lib/models/badge.dart': '''
import 'package:ratel/ratel.dart';

class Badge {
  Badge(this.name);

  Badge.of(@NotBlank() this.name);

  final String name;
}
''',
    'lib/models/ticket.dart': '''
import 'package:ratel/ratel.dart';

class Ticket {
  Ticket._(this.title);

  factory Ticket.open(@NotBlank() String title) => Ticket._(title);

  factory Ticket.fromJson(Map<String, dynamic> json) =>
      Ticket.open(json['title'] as String);

  final String title;
}
''',
    'lib/models/outgoing.dart': '''
import 'package:ratel/ratel.dart';

class Outgoing {
  Outgoing(this.count);

  @Email()
  final int count;
}
''',
    'lib/misused_controller.dart': '''
import 'dart:io';

import 'package:ratel/ratel.dart';

import 'constraints/anything.dart';
import 'models/badge.dart';
import 'models/box.dart';
import 'models/hidden.dart';
import 'models/limits.dart';
import 'models/outgoing.dart';
import 'models/profile.dart';
import 'models/stray.dart';
import 'models/ticket.dart';

@Controller('/misused')
class MisusedController {
  @Post('/profile')
  Future<Response> profile(@Body() Profile profile) async => Response.json();

  @Post('/limits')
  Future<Response> limits(@Body() Limits limits) async => Response.json();

  @Post('/hidden')
  Future<Response> hidden(@Body() Hidden hidden) async => Response.json();

  @Post('/stray')
  Future<Response> stray(@Body() Stray stray) async => Response.json();

  @Post('/badge')
  Future<Response> badge(@Body() Badge badge) async => Response.json();

  @Post('/ticket')
  Future<Response> ticket(@Body() Ticket ticket) async => Response.json();

  @Post('/text')
  Future<Response> text(@Body() Box<String> box) async => Response.json();

  @Post('/number')
  Future<Response> number(@Body() Box<int> box) async => Response.json();

  @Get('/outgoing')
  Future<Outgoing> outgoing() async => Outgoing(1);

  @Get('/parameters')
  Future<Response> parameters(
    @Param() @Email() int? age,
    @Param() @Size(min: 5, max: 2) String? q,
    @Anything() RequestContext ctx,
  ) async =>
      Response.json();

  @Post('/body')
  Future<Response> body(@Body() @Anything() Box<String> box) async =>
      Response.json();

  @Socket('/chat')
  Future<void> chat(@Anything() WebSocket socket) async {}
}
''',
  };
}
