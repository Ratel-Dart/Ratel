abstract final class ScratchConstructors {
  static const people = {
    'people': {
      'lib/named.dart': '''
import 'package:ratel/ratel.dart';

class Named {
  Named(@NotBlank() this.name);

  final String name;
}
''',
    },
  };

  static const forms = {
    'lib/models/worker.dart': '''
import 'package:people/named.dart';

class Worker extends Named {
  Worker(String name, {this.desk}) : super(name);

  final int? desk;
}
''',
    'lib/models/alias.dart': '''
import 'package:ratel/ratel.dart';

class Alias {
  Alias(String code) : this._(code);

  Alias._(@Size(max: 3) this.code);

  final String code;
}
''',
    'lib/models/label.dart': '''
import 'package:ratel/ratel.dart';

class Label {
  factory Label(String text) = _Label;

  Label._(this.text);

  final String text;
}

class _Label extends Label {
  _Label(@NotBlank() super.text) : super._();
}
''',
    'lib/models/guest.dart': '''
import 'package:ratel/ratel.dart';

class Guest {
  Guest(@NotBlank() this.nick);

  Guest.of(@NotBlank() this.nick);

  final String nick;
}
''',
    'lib/models/signup.dart': '''
import 'package:people/named.dart';
import 'package:ratel/ratel.dart';

class Signup {
  Signup._({
    @NotBlank() required this.name,
    @Min(1) required this.age,
    @NotBlank() required String city,
    required Named sponsor,
  })  : _city = city,
        _sponsor = sponsor;

  factory Signup.fromJson(Map<String, dynamic> json) => Signup._(
        name: json['name'] as String,
        age: json['age'] as int,
        city: json['town'] as String,
        sponsor: Named(json['sponsor'] as String),
      );

  final String name;
  final int age;
  final String _city;
  final Named _sponsor;

  String get city => _city;

  Named get sponsor => _sponsor;
}
''',
    'lib/models/account.dart': '''
import 'package:ratel/ratel.dart';

class Account {
  Account(this.id) : email = 'a@b.c';

  Account.open(this.id, @Email() this.email);

  factory Account.fromJson(Map<String, dynamic> json) =>
      Account.open(json['id'] as int, json['email'] as String);

  final int id;
  final String email;
}
''',
    'lib/forms_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'models/account.dart';
import 'models/alias.dart';
import 'models/guest.dart';
import 'models/label.dart';
import 'models/signup.dart';
import 'models/worker.dart';

@Controller('/forms')
class FormsController {
  @Post('/workers')
  Future<Response> hire(@Body() Worker worker) async => Response.json();

  @Post('/aliases')
  Future<Response> alias(@Body() Alias alias) async => Response.json();

  @Post('/labels')
  Future<Response> label(@Body() Label label) async => Response.json();

  @Post('/guests')
  Future<Response> invite(@Body() Guest guest) async => Response.json();

  @Post('/signups')
  Future<Response> signUp(@Body() Signup signup) async => Response.json();

  @Post('/accounts')
  Future<Response> open(@Body() Account account) async => Response.json();
}
''',
    'bin/probe.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:forms/models/account.dart';
import 'package:forms/models/alias.dart';
import 'package:forms/models/guest.dart';
import 'package:forms/models/label.dart';
import 'package:forms/models/signup.dart';
import 'package:forms/models/worker.dart';
import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  final codecs = JsonCodecs(RatelAppManifest.manifest.jsonCodecs);

  List<String> decode(Type type, Map<String, Object?> json) {
    final report = FieldReport();
    try {
      codecs.forType(type)!.decode!(JsonFields(json, report));
      report.verify();
      return const [];
    } on ValidationException catch (failure) {
      return [for (final error in failure.errors) '$error'];
    }
  }

  stdout.writeln(jsonEncode({
    'worker': decode(Worker, {'name': ''}),
    'alias': decode(Alias, {'code': 'long'}),
    'label': decode(Label, {'text': ' '}),
    'guest': decode(Guest, {'nick': ''}),
    'signup': decode(Signup, {'name': '', 'age': 0, 'town': '', 'sponsor': ''}),
    'account': decode(Account, {'id': 1, 'email': 'nobody'}),
    'good': [
      ...decode(Worker, {'name': 'Ada'}),
      ...decode(Alias, {'code': 'abc'}),
      ...decode(Label, {'text': 'a'}),
      ...decode(Guest, {'nick': 'a'}),
      ...decode(
        Signup,
        {'name': 'Ada', 'age': 1, 'town': 'Rio', 'sponsor': 'Bo'},
      ),
      ...decode(Account, {'id': 1, 'email': 'a@b.c'}),
    ],
  }));
}
''',
  };
}
