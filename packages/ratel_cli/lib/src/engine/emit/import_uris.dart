import 'package:path/path.dart' as p;

import '../analysis/sdk_libraries.dart';

final class ImportUris {
  ImportUris(this.outputDirectory);

  final String outputDirectory;

  String resolve(Uri library, {String? name}) {
    final text = library.toString();
    if (library.isScheme('dart')) {
      return SdkLibraries.importOf(library, name) ?? text;
    }
    if (library.isScheme('package')) {
      final segments = library.pathSegments;
      if (segments.isNotEmpty && segments.first == 'ratel') {
        return 'package:ratel/ratel.dart';
      }
      return text;
    }
    return relativeFile(library.toFilePath());
  }

  String relativeFile(String path) => p.url.joinAll(
        p.split(p.relative(path, from: outputDirectory)),
      );
}
