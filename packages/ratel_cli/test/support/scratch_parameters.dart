abstract final class ScratchParameters {
  static const readable = {
    'lib/types.dart': '''
enum Kind { small, large }

enum _Hidden { on, off }

typedef Shown = _Hidden;
typedef MaybeKind = Kind?;
typedef MaybeCount = int?;
typedef MaybeNote = Note?;

final class Note {
  const Note(this.text);

  final String text;
}

extension type const UserId(int value) {}
extension type const Label(String value) {}
extension type const Moment(DateTime value) {}
extension type const Grade(Kind value) {}
''',
    'lib/parameters_controller.dart': r'''
import 'package:ratel/ratel.dart';

import 'types.dart';

@Controller()
class ParametersController {
  @Get('/kinds/:kind')
  Future<String> path(@PathParam('kind') Kind kind) async => _show(kind);

  @Get('/days/:day')
  Future<String> day(@PathParam('day') DateTime day) async => _show(day);

  @Get('/query')
  Future<List<String>> query({
    @Param() Kind? kind,
    @Param() DateTime? at,
    @Param() Uri? link,
    @Param() BigInt? big,
    @Param() Shown? shown,
    @Param() MaybeKind maybeKind,
    @Param() MaybeCount maybeCount,
    @Param() UserId? user,
    @Param() Label? label,
    @Param() Moment? moment,
    @Param() Grade? grade,
    @Param() Pattern? pattern,
  }) async =>
      [
        for (final value in [
          kind,
          at,
          link,
          big,
          shown,
          maybeKind,
          maybeCount,
          user,
          label,
          moment,
          grade,
          pattern,
        ])
          _show(value),
      ];

  @Post('/notes')
  Future<String> note(@Body() MaybeNote note) async => _show(note?.text);

  @Get('/sent')
  Future<List<String>> sent(
    @Header('X-Kind') Kind kind,
    @CookieParam('since') DateTime since,
  ) async =>
      [_show(kind), _show(since)];

  static String _show(Object? value) => switch (value) {
        DateTime() => value.toIso8601String(),
        Enum() => value.name,
        String() => 'text $value',
        _ => '$value',
      };
}
''',
    'bin/server.dart': '''
void main() {}
''',
    'tool/probe.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:ratel/ratel.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

Future<void> main() async {
  final server = RatelServer(
    port: 0,
    logToConsole: false,
    registry: RatelRegistry.fromManifest(RatelAppManifest.manifest),
  );
  await server.startServer();
  final client = HttpClient();
  final answers = <Object?>[];
  for (final (method, path) in [
    ('GET', '/kinds/large'),
    ('GET', '/kinds/huge'),
    ('GET', '/days/2026-01-02'),
    ('GET', '/days/today'),
    ('GET', '/query'),
    ('GET', '/query?kind=&at=&big=&maybeKind=&maybeCount='),
    (
      'GET',
      '/query?kind=small&at=2026-01-02T03:04:05Z&link=/a'
          '&big=12345678901234567890&shown=off&maybeKind=large&maybeCount=3'
          '&user=7&label=x&moment=2026-01-02&grade=large&pattern=p',
    ),
    (
      'GET',
      '/query?kind=Small&at=x&link=http://[&big=1.5&shown=no&maybeKind=1'
          '&maybeCount=y&user=z&moment=now&grade=0',
    ),
    ('GET', '/sent'),
    ('POST', '/notes'),
  ]) {
    final request = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${server.boundPort}$path'),
    );
    if (method == 'POST') {
      request.headers.contentType = ContentType.json;
      request.write('{"text":"hi"}');
    }
    if (path == '/sent') {
      request.headers.set('X-Kind', 'small');
      request.cookies.add(Cookie('since', '2026-01-02'));
    }
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    final json = body.startsWith(RegExp(r'[\[{]')) ? jsonDecode(body) : body;
    answers.add([
      response.statusCode,
      if (json case {'errors': final List<Object?> errors})
        {
          for (final error in errors.cast<Map<String, Object?>>())
            error['field']: error['message'],
        }
      else
        json,
    ]);
  }
  client.close(force: true);
  await server.stop(force: true);
  print(jsonEncode(answers));
}
''',
  };

  static const unreadable = {
    'lib/types.dart': '''
class Span {}

enum _Hidden { on, off }

enum Box<T> { full, empty }

extension type const Secret(_Hidden value) {}
extension type const Spans(List<Span> value) {}
''',
    'lib/refused_controller.dart': '''
import 'dart:io';

import 'package:ratel/ratel.dart';

import 'types.dart';

enum _Local { a }

class _Note {}

extension type const _Code(String value) {}

@Controller('/refused')
class RefusedController {
  @Get('/:id')
  Future<String> show(
    @PathParam('id') Span id,
    @Param() List<String>? tags,
    @Param() Map<String, String>? filter,
    @Param() Duration? wait,
    @Header('X-Local') _Local? local,
    @CookieParam('secret') Secret? secret,
    @Param() Box<int>? box,
    @Param() Spans? spans,
    @Param() (int, int)? pair,
    @Param() ContentType? type,
    @Param() _Note? note,
    @Param() _Code? code,
    @Param() String? fine,
  ) async =>
      '';
}
''',
    'bin/server.dart': '''
void main() {}
''',
  };
}
