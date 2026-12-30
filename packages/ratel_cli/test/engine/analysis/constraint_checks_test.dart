import 'package:ratel_cli/src/engine/diagnostics/diagnostic_codes.dart';
import 'package:ratel_cli/src/engine/diagnostics/ratel_diagnostic.dart';
import 'package:ratel_cli/src/engine/generation_result.dart';
import 'package:test/test.dart';

import '../../support/scratch_constraints.dart';
import '../../support/scratch_project.dart';

void main() {
  late ScratchProject project;
  late GenerationResult result;

  setUpAll(() async {
    project =
        await ScratchProject.create('misused', ScratchConstraints.misused);
    result = await project.generate();
  });

  tearDownAll(() => project.dispose());

  List<RatelDiagnostic> all(String code) => [
        for (final diagnostic in result.diagnostics)
          if (diagnostic.code == code) diagnostic,
      ];

  RatelDiagnostic about(String code, String subject) => all(code)
      .singleWhere((diagnostic) => diagnostic.message.startsWith(subject));

  test('writes nothing and reports only constraint problems', () {
    expect(result.files, isEmpty);
    expect(
      result.diagnostics.map((diagnostic) => diagnostic.code).toSet(),
      {
        DiagnosticCodes.constraintUnsupportedType,
        DiagnosticCodes.constraintInvalidArgument,
        DiagnosticCodes.constraintNotCopyable,
        DiagnosticCodes.constraintMisplaced,
      },
    );
  });

  group('a constraint on a type it cannot check', () {
    const code = DiagnosticCodes.constraintUnsupportedType;
    const profile = 'MisusedController.profile -> Profile';

    test('names the field, its type and what the constraint checks', () {
      final age = about(code, '$profile.age');
      expect(
        age.message,
        '$profile.age has type int?, but @Email() checks only String. Remove '
        'the annotation or change the type.',
      );
      expect(age.path, endsWith('profile.dart'));
      expect(age.line, 17);
    });

    test('covers every built-in constraint', () {
      expect(
        about(code, '$profile.name').message,
        contains('has type String, but @Min(1) checks only num'),
      );
      expect(
        about(code, '$profile.count').message,
        contains('has type int, but @Size(max: 3) checks only a String, an '
            'Iterable or a Map'),
      );
      expect(
        about(code, '$profile.tags').message,
        contains('has type List<String>, but @NotBlank() checks only String'),
      );
      expect(
        about(code, '$profile.extra').message,
        contains('has type dynamic, but @NotBlank() checks only String'),
      );
    });

    test('points at the constructor parameter that carries it', () {
      final joined = about(code, '$profile.joined');
      expect(joined.message, contains('has type DateTime, but @Min(1)'));
      expect(joined.line, 13);
    });

    test('accepts any type for a constraint that names none', () {
      expect(
        result.diagnostics.where((d) => d.message.contains('Profile.free')),
        isEmpty,
      );
    });

    test('looks at each instantiation of a generic DTO', () {
      final boxes = [
        for (final diagnostic in all(code))
          if (diagnostic.message.contains('Box.value')) diagnostic.message,
      ];
      expect(boxes.single, contains('Box.value has type int'));
    });

    test('covers route parameters', () {
      final age =
          about(code, 'The parameter age of MisusedController.parameters');
      expect(age.message, contains('has type int?, but @Email()'));
      expect(age.path, endsWith('misused_controller.dart'));
      expect(age.line, 46);
    });

    test('ignores a class that is never decoded', () {
      expect(
        result.diagnostics.where((d) => d.message.contains('Outgoing')),
        isEmpty,
      );
    });
  });

  group('an impossible argument', () {
    const code = DiagnosticCodes.constraintInvalidArgument;
    const limits = 'MisusedController.limits -> Limits';

    test('covers a size whose limits cross', () {
      expect(
        about(code, '$limits.crossed').message,
        '$limits.crossed is marked @Size(min: 5, max: 2), but no value has a '
        'size of at least 5 and at most 2. Make max at least as large as min.',
      );
      expect(
        about(code, 'The parameter q of MisusedController.parameters').line,
        47,
      );
    });

    test('covers a negative size', () {
      for (final field in ['below', 'above']) {
        expect(
          about(code, '$limits.$field').message,
          contains('a size is never negative'),
          reason: field,
        );
      }
    });

    test('covers a pattern that does not compile', () {
      final pattern = about(code, '$limits.pattern');
      expect(
        pattern.message,
        contains('is not a valid regular expression (Unterminated group)'),
      );
      expect(pattern.line, 20);
    });

    test('covers an escape that Unicode mode does not know', () {
      expect(
        about(code, '$limits.escape').message,
        contains('is not a valid regular expression (Invalid escape)'),
      );
    });

    test('accepts limits that meet', () {
      expect(
        result.diagnostics.where((d) => d.message.contains('Limits.fine')),
        isEmpty,
      );
    });
  });

  test('a constraint generated code cannot repeat', () {
    const code = DiagnosticCodes.constraintNotCopyable;
    const hidden = 'MisusedController.hidden -> Hidden';
    expect(all(code), hasLength(3));
    expect(
      about(code, '$hidden.private').message,
      contains('is marked @_Private(), which Ratel cannot copy'),
    );
    expect(
      about(code, '$hidden.tested').message,
      contains('is marked @Check(Check.even), which Ratel cannot copy'),
    );
    expect(
      about(code, '$hidden.grade').message,
      allOf(
        contains('is marked @OfKind.secret, which Ratel cannot copy'),
        contains('public enum values'),
      ),
    );
  });

  test('a constraint where nothing would check it', () {
    const code = DiagnosticCodes.constraintMisplaced;
    const stray = 'MisusedController.stray -> Stray';
    expect(
      all(code).map((d) => d.message.split(RegExp(', but|, which')).first),
      unorderedEquals([
        '$stray is a class marked @Anything()',
        '$stray._secret is marked @NotBlank()',
        '$stray.shared is marked @NotBlank()',
        '$stray.fixed is marked @NotBlank()',
        '$stray.total is marked @Max(3)',
        'MisusedController.badge -> Badge.of(name) is marked @NotBlank()',
        'MisusedController.ticket -> Ticket.open(title) is marked @NotBlank()',
        'The parameter ctx of MisusedController.parameters is marked '
            '@Anything()',
        'The parameter box of MisusedController.body is marked @Anything()',
        'The parameter socket of MisusedController.chat is marked @Anything()',
      ]),
    );
    final badge = about(code, 'MisusedController.badge -> Badge.of(name)');
    expect(
      badge.message,
      endsWith('but Ratel does not check the parameters of that constructor. '
          'Move the constraint to a public field, or remove it.'),
    );
    expect(badge.path, endsWith('badge.dart'));
    expect(badge.line, 6);
  });
}
