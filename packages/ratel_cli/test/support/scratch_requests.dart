abstract final class ScratchRequests {
  static const app = {
    'lib/requests.dart': r'''
class Clock {
  String get name => 'clock';
}

class Called {
  Called(this.clock);

  final Clock clock;

  String get text => 'called ${clock.name}';
}

class Named {
  Named(this.clock);

  final Clock clock;

  String get text => 'named ${clock.name}';
}

class Inferred {
  Inferred(this.clock);

  final Clock clock;

  String get text => 'inferred ${clock.name}';
}
''',
    'lib/asking.dart': '''
import 'package:ratel/ratel.dart';

import 'requests.dart';

abstract final class Asking {
  static List<String> answers() {
    final named = Injector().get<Named>;
    final Inferred Function() inferred = Injector().get;
    return [
      Injector().get<Called>().text,
      named().text,
      inferred().text,
    ];
  }
}
''',
    'bin/server.dart': '''
void main() {}
''',
    'tool/probe.dart': '''
import 'package:ratel/runtime.dart';
import 'package:requests/asking.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  RatelRuntime.install(RatelAppManifest.manifest);
  Asking.answers().forEach(print);
}
''',
  };
}
