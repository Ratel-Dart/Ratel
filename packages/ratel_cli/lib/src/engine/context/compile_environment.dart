import '../model/generation_mode.dart';

abstract final class CompileEnvironment {
  static const _libraries = [
    'async',
    'cli',
    'collection',
    'concurrent',
    'convert',
    'core',
    'developer',
    'ffi',
    'io',
    'isolate',
    'math',
    'nativewrappers',
    'typed_data',
    'vmservice_io',
  ];

  static Map<String, String> of(GenerationMode mode) => {
        for (final library in _libraries) 'dart.library.$library': 'true',
        ...switch (mode) {
          GenerationMode.build => const {'dart.vm.product': 'true'},
          GenerationMode.dev => const {
              'dart.library.mirrors': 'true',
              'dart.vm.product': 'false',
            },
          GenerationMode.test => const {'dart.library.mirrors': 'true'},
        },
      };
}
