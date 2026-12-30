import 'dart:io';

import 'package:path/path.dart' as p;

abstract final class ScratchAdvice {
  static const real = 'Paddle slowly';

  static void writeInto(Directory app) {
    for (final MapEntry(key: path, value: contents) in _files.entries) {
      File(p.join(app.path, path))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(contents);
    }
  }

  static const _files = {
    'lib/services/advice_book.dart': '''
class AdviceBook {
  String first() => '$real';
}
''',
    'lib/services/advice_service.dart': '''
import 'advice_book.dart';

final class AdviceService {
  const AdviceService(this.book, {this.suffix = ''});

  final AdviceBook book;
  final String suffix;

  String advise() => book.first() + suffix;
}
''',
    'lib/controllers/advice_controller.dart': '''
import 'package:hello_app/services/advice_service.dart';
import 'package:ratel/ratel.dart';

@Controller('/advice')
class AdviceController {
  AdviceController(this.service);

  final AdviceService service;

  @Get('/')
  Future<Response> advise() async => Response.text(data: service.advise());
}
''',
    'test/fake_advice_book.dart': '''
import 'package:hello_app/services/advice_book.dart';

final class FakeAdviceBook implements AdviceBook {
  @override
  String first() => 'Fake advice';
}
''',
    'test/advice_test.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:hello_app/services/advice_book.dart';
import 'package:ratel/ratel.dart';
import 'package:test/test.dart';

import 'fake_advice_book.dart';

void main() {
  setUp(() => Injector.ambient = Injector.scoped());

  Future<String> advice() async {
    final server = RatelServer(port: 0);
    await server.startServer();
    addTearDown(() => server.stop(force: true));
    final client = HttpClient();
    addTearDown(client.close);
    final request = await client.get('localhost', server.boundPort!, '/advice');
    final response = await request.close();
    return response.transform(utf8.decoder).join();
  }

  test('replaces a dependency with a fake', () async {
    Injector().put<AdviceBook>(FakeAdviceBook.new);
    expect(await advice(), 'Fake advice');
  });

  test('builds the real one in the next test', () async {
    expect(await advice(), 'Paddle slowly');
  });
}
''',
  };
}
