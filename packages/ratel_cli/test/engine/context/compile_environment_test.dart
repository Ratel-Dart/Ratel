import 'package:ratel_cli/src/engine/context/compile_environment.dart';
import 'package:ratel_cli/src/engine/model/generation_mode.dart';
import 'package:test/test.dart';

void main() {
  test('declares what the VM that runs the tests declares', () {
    const actual = {
      'dart.library.async': String.fromEnvironment('dart.library.async'),
      'dart.library.cli': String.fromEnvironment('dart.library.cli'),
      'dart.library.collection':
          String.fromEnvironment('dart.library.collection'),
      'dart.library.concurrent':
          String.fromEnvironment('dart.library.concurrent'),
      'dart.library.convert': String.fromEnvironment('dart.library.convert'),
      'dart.library.core': String.fromEnvironment('dart.library.core'),
      'dart.library.developer':
          String.fromEnvironment('dart.library.developer'),
      'dart.library.ffi': String.fromEnvironment('dart.library.ffi'),
      'dart.library.html': String.fromEnvironment('dart.library.html'),
      'dart.library.io': String.fromEnvironment('dart.library.io'),
      'dart.library.isolate': String.fromEnvironment('dart.library.isolate'),
      'dart.library.js_interop':
          String.fromEnvironment('dart.library.js_interop'),
      'dart.library.math': String.fromEnvironment('dart.library.math'),
      'dart.library.mirrors': String.fromEnvironment('dart.library.mirrors'),
      'dart.library.nativewrappers':
          String.fromEnvironment('dart.library.nativewrappers'),
      'dart.library.typed_data':
          String.fromEnvironment('dart.library.typed_data'),
      'dart.library.ui': String.fromEnvironment('dart.library.ui'),
      'dart.library.vmservice_io':
          String.fromEnvironment('dart.library.vmservice_io'),
      'dart.vm.product': String.fromEnvironment('dart.vm.product'),
    };
    final declared = {
      for (final MapEntry(:key, :value) in actual.entries)
        if (value.isNotEmpty) key: value,
    };

    expect(CompileEnvironment.of(GenerationMode.test), declared);
    expect(
      CompileEnvironment.of(GenerationMode.dev),
      {...declared, 'dart.vm.product': 'false'},
    );
  });

  test('a native binary is a product build without mirrors', () {
    final native = CompileEnvironment.of(GenerationMode.build);
    expect(native['dart.vm.product'], 'true');
    expect(native, isNot(contains('dart.library.mirrors')));
    expect(native['dart.library.io'], 'true');
  });
}
