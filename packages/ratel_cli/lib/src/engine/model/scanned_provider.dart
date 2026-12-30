import 'package:analyzer/dart/element/type.dart';

import 'scanned_dependency.dart';

final class ScannedProvider {
  const ScannedProvider({
    required this.type,
    this.dependencies = const [],
    this.obstacle,
  });

  final InterfaceType type;
  final List<ScannedDependency> dependencies;
  final String? obstacle;

  String get name => type.element.name ?? '';
}
