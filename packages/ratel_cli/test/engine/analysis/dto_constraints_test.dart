import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/scratch_constructors.dart';
import '../../support/scratch_project.dart';

void main() {
  late ScratchProject project;
  late Map<String, Object?> probe;

  setUpAll(() async {
    project = await ScratchProject.create(
      'forms',
      ScratchConstructors.forms,
      packages: ScratchConstructors.people,
    );
    final result = await project.generate(write: true);
    expect(result.diagnostics, isEmpty);
    final run = await project.run(p.join('bin', 'probe.dart'));
    expect(run.exitCode, 0, reason: '${run.stdout}${run.stderr}');
    probe = jsonDecode('${run.stdout}'.trim()) as Map<String, Object?>;
  });

  tearDownAll(() => project.dispose());

  test('reads the parameters of every constructor the unnamed one runs', () {
    expect(probe['worker'], ['name must not be blank']);
    expect(probe['alias'], ['code size must be at most 3']);
    expect(probe['label'], ['text must not be blank']);
  });

  test('reads any constructor of a class with its own fromJson', () {
    expect(probe['signup'], [
      'name must not be blank',
      'age must be at least 1',
      'city must not be blank',
      'sponsor.name must not be blank',
    ]);
    expect(probe['account'], ['email must be a valid email address']);
  });

  test('accepts a constraint repeated on a constructor nobody calls', () {
    expect(probe['guest'], ['nick must not be blank']);
  });

  test('lets good values through', () {
    expect(probe['good'], isEmpty);
  });
}
