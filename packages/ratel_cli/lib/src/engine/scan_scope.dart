import 'dart:io';

import 'package:path/path.dart' as p;

abstract final class ScanScope {
  static List<String> files(String root, {String? entrypoint}) {
    final directories = <String>{p.join(root, 'lib')};
    final found = <String>{};
    if (entrypoint != null) {
      final segments = p.split(p.relative(entrypoint, from: root));
      if (segments.length > 1) {
        directories.add(p.join(root, segments.first));
      } else {
        found.add(p.normalize(entrypoint));
      }
    }
    for (final directory in directories) {
      found.addAll(_candidates(Directory(directory)));
    }
    return found.toList()..sort();
  }

  static List<String> project(String root) =>
      _candidates(Directory(root)).toList()..sort();

  static Iterable<String> _candidates(Directory folder) sync* {
    if (!folder.existsSync()) return;
    for (final entity in folder.listSync(followLinks: false)) {
      final path = p.normalize(entity.absolute.path);
      if (p.basename(path).startsWith('.')) continue;
      if (entity is Directory) yield* _candidates(entity);
      if (entity is File && _isSource(path)) yield path;
    }
  }

  static bool _isSource(String path) =>
      path.endsWith('.dart') && !path.endsWith('.ratel.dart');
}
