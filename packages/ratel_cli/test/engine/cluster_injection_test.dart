import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ratel_cli/src/engine/model/generation_mode.dart';
import 'package:ratel_cli/src/process/dart_sdk.dart';
import 'package:test/test.dart';

import '../support/cli_harness.dart';
import '../support/engine_harness.dart';

void main() {
  test('every isolate of a cluster builds its own controllers', () async {
    final root = EngineHarness.fixture('kitchen_sink');
    final result = await EngineHarness.generateAt(
      root,
      packageName: 'kitchen_sink_app',
      entrypoint: 'bin/cluster.dart',
      mode: GenerationMode.dev,
      write: true,
    );
    expect(result.diagnostics, isEmpty);

    final entry = p.join(
      EngineHarness.outputAt(root, GenerationMode.dev),
      'cluster.dart',
    );
    final process = await Process.start(
      DartSdk.dart,
      ['run', entry],
      workingDirectory: root,
    );
    addTearDown(() => CliHarness.kill(process));
    process.stderr.transform(utf8.decoder).listen(stderr.write);
    final listening = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .where((line) => line.startsWith('listening'))
        .take(2)
        .toList()
        .timeout(const Duration(seconds: 90));
    final ports = [
      for (final line in listening) int.parse(line.split(' ').last),
    ];

    expect(ports.toSet(), hasLength(2));
    for (final port in ports) {
      expect(await CliHarness.get(port, '/greet?name=Ada'), (200, 'Ahoy, Ada'));
      expect(
        await CliHarness.get(port, '/greet/visits'),
        (200, '{"visits":1}'),
      );
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
