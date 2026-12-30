import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/src/dart/analysis/analysis_context_collection.dart';

import '../model/generation_mode.dart';
import 'compile_environment.dart';

abstract final class ProjectContexts {
  static AnalysisContextCollection open(
    String root, {
    required String sdkPath,
    required GenerationMode mode,
  }) =>
      AnalysisContextCollectionImpl(
        includedPaths: [root],
        sdkPath: sdkPath,
        declaredVariables: CompileEnvironment.of(mode),
      );
}
