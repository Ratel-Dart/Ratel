import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/generated_code.dart';
import '../../support/scratch_inspections.dart';
import '../../support/scratch_project.dart';

void main() {
  late ScratchProject project;
  late String manifestPath;
  late String manifest;
  late Map<String, Object?> probe;

  setUpAll(() async {
    project = await ScratchProject.create('depot', ScratchInspections.depot);
    final result = await project.generate(write: true);
    expect(result.hasErrors, isFalse, reason: '${result.diagnostics}');
    manifestPath = p.join(project.output, 'ratel_app_manifest.dart');
    manifest = File(manifestPath).readAsStringSync();
    final run = await project.run(p.join('bin', 'probe.dart'));
    expect(run.exitCode, 0, reason: '${run.stdout}${run.stderr}');
    probe = jsonDecode('${run.stdout}'.trim()) as Map<String, Object?>;
  });

  tearDownAll(() => project.dispose());

  test('the generated checks analyze with no errors or warnings', () async {
    expect(await GeneratedCode.problems([manifestPath]), {
      manifestPath: isEmpty,
    });
    expect(GeneratedCode.hasComments(manifestPath), isFalse);
  });

  test('accepts a good object, even one that points back at itself', () {
    expect(probe['shipment'], isEmpty);
    expect(probe['envelope'], isEmpty);
  });

  test('checks everything nested inside a class with its own fromJson', () {
    expect(probe['broken'], [
      'code must not be blank',
      'origin.street must not be blank',
      'origin.zip size must be at most 3',
      'stop.street must not be blank',
      'items[1].count must be at least 1',
      'depots["north"][1].street must not be blank',
      'prices["5"].cents must be at least 0',
      'parcel.label must not be blank',
      'parcel.place.street must not be blank',
    ]);
  });

  test('places the errors under the field that holds the object', () {
    expect(probe['brokenEnvelope'], [
      'shipment.origin.street must not be blank',
      'note must not be blank',
    ]);
  });

  test('follows only classes that lead to a constraint', () {
    expect(manifest, isNot(contains('_checkPlain')));
    expect(manifest, isNot(contains("'plain', () => value.plain")));
    expect(
      manifest,
      matches(RegExp(r'=>\n      i\d+\.Plain\.fromJson\(fields\.json\);')),
    );
  });

  test('skips the members a good object leaves unset', () {
    expect(probe['ledger'], isEmpty);
    expect(probe['lateLedger'], [
      'note must not be blank',
      'vault.street must not be blank',
      'office.street must not be blank',
    ]);
  });

  test('checks a class that is a collection as well as its items', () {
    expect(probe['brokenLedger'], [
      'page.total must be at least 1',
      'page[0].count must be at least 1',
      'roll.total must be at least 1',
      'roll[0].count must be at least 1',
      'prices.currency must not be blank',
      'prices["a"].cents must be at least 0',
    ]);
  });

  test('leaves computed members alone', () {
    expect(manifest, isNot(contains('value.negated')));
    expect(manifest, isNot(contains("nested('fallback'")));
  });
}
