import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/generated_code.dart';
import '../../support/scratch_constraints.dart';
import '../../support/scratch_project.dart';

void main() {
  late ScratchProject project;
  late String manifestPath;
  late String manifest;
  late Map<String, Object?> probe;

  setUpAll(() async {
    project =
        await ScratchProject.create('guarded', ScratchConstraints.guarded);
    final result = await project.generate(write: true);
    expect(result.hasErrors, isFalse, reason: '${result.diagnostics}');
    manifestPath = p.join(project.output, 'ratel_app_manifest.dart');
    manifest = File(manifestPath).readAsStringSync();
    final run = await project.run(p.join('bin', 'probe.dart'));
    expect(run.exitCode, 0, reason: '${run.stdout}${run.stderr}');
    probe = jsonDecode('${run.stdout}'.trim()) as Map<String, Object?>;
  });

  tearDownAll(() => project.dispose());

  test('the generated decoders analyze with no errors or warnings', () async {
    expect(await GeneratedCode.problems([manifestPath]), {
      manifestPath: isEmpty,
    });
    expect(GeneratedCode.hasComments(manifestPath), isFalse);
  });

  test('copies constraints as const expressions', () {
    expect(
      manifest,
      matches(RegExp(r'constraints: const \[i\d+\.Within\.window\('
          r'i\d+\.Window\(1, 5, edge: i\d+\.Edge\.open\)\)\]')),
    );
    expect(
      manifest,
      matches(RegExp(r"i\d+\.OneOf<String>\(<String>\['eu', 'us'\]\)")),
    );
    expect(
      manifest,
      matches(RegExp(r"i\d+\.Min\(18, message: 'must be an adult'\)")),
    );
  });

  test('writes a constraint on a field and its parameter only once', () {
    expect(
      manifest,
      matches(RegExp(r"'lines',\n.*\n"
          r'      constraints: const \[i\d+\.Size\(min: 1\)\],')),
    );
  });

  test('copies a const object that is a default value', () {
    expect(manifest, matches(RegExp(r'const i\d+\.Rate\(2\)')));
  });

  test('builds the object when every value fits', () {
    expect(probe['order'], 'Order');
    expect(probe['employee'], 'Employee');
    expect(probe['parcel'], 'Parcel');
  });

  test('reports every problem of a nested body at once', () {
    expect(probe['badOrder'], [
      'Order',
      'source must not be blank',
      'region must be one of eu, us',
      'lines[0].name must not be blank',
      'lines[0].age must be an adult',
      'lines[1].name is required',
      'lines[1].age must be an integer',
      'priority must be within 1..5',
      'names size must be at most 2',
      'limit must be at most 50',
      'note must not be blank',
      'token size must be at least 2',
    ]);
  });

  test('reports every missing field at once', () {
    expect(probe['emptyOrder'], [
      'Order',
      'source is required',
      'region is required',
      'lines is required',
      'token is required',
    ]);
  });

  test('checks the initial value of a mutable field the JSON leaves out', () {
    expect(probe['defaultedNote'], ['Order', 'note must not be blank']);
    expect(probe['nullNote'], ['Order', 'note is required']);
  });

  test('checks the size of a collection next to its bad items', () {
    expect(probe['crowdedOrder'], [
      'Order',
      'lines size must be at least 1',
      'names[2] must be a string',
      'names size must be at most 2',
    ]);
  });

  test(
      'reads constraints off primary and super constructor parameters '
      'and off interfaces', () {
    expect(probe['badEmployee'], [
      'Employee',
      'name must not be blank',
      r'badge must match E-\d+',
      'age must be an adult',
      'email must be a valid email address',
    ]);
  });

  test('checks a generic DTO', () {
    expect(probe['badLabel'], [
      'Labelled<String>',
      'label must not be blank',
      'items size must be at most 1',
    ]);
  });

  test('checks an object after its own fromJson built it', () {
    expect(probe['badParcel'], [
      'Parcel',
      'owner.years must be an adult',
      'owner.firstName must not be blank',
      'count must be an integer',
    ]);
  });

  test('reports a fromJson that refuses the values with the other errors', () {
    expect(probe['castParcel'], [
      'Parcel',
      'owner must be a valid Imported',
      'count is required',
    ]);
    expect(probe['parsedParcel'], [
      'Parcel',
      'owner must be a valid Imported',
    ]);
  });

  test('hands route parameters their constraints', () {
    expect(probe['parameter'], ['order: ', 'page: must be one of 1, 2']);
  });
}
