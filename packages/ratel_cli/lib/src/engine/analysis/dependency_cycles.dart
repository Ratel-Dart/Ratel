import 'package:analyzer/dart/element/type.dart';

import '../diagnostics/diagnostic_codes.dart';
import '../diagnostics/element_diagnostics.dart';
import '../diagnostics/ratel_diagnostic.dart';
import '../model/scanned_dependency.dart';
import '../model/scanned_provider.dart';
import 'json_types.dart';

final class DependencyCycles {
  DependencyCycles._(this._providers);

  final Map<String, ScannedProvider> _providers;
  final List<DartType> _pending = [];
  final Set<ScannedProvider> _finished = {};
  final List<(ScannedProvider, ScannedDependency)> _path = [];
  final List<RatelDiagnostic> _found = [];

  static List<RatelDiagnostic> find(
    List<InterfaceType> roots,
    Iterable<ScannedProvider> providers,
  ) {
    final cycles = DependencyCycles._({
      for (final provider in providers)
        if (provider.obstacle == null) JsonTypes.key(provider.type): provider,
    });
    cycles._pending.addAll(roots.reversed);
    while (cycles._pending.isNotEmpty) {
      cycles._visit(cycles._pending.removeLast());
    }
    return cycles._found;
  }

  void _visit(DartType type) {
    final provider = _providers[JsonTypes.key(type)];
    if (provider == null) return;
    final start = _path.indexWhere((step) => step.$1 == provider);
    if (start >= 0) {
      _found.add(_report(_path.sublist(start)));
      return;
    }
    if (_finished.contains(provider)) return;
    for (final dependency in provider.dependencies) {
      if (dependency.isRequired) {
        _path.add((provider, dependency));
        _visit(dependency.type);
        _path.removeLast();
      } else if (dependency.defaultValue == null) {
        _pending.add(dependency.type);
      }
    }
    _finished.add(provider);
  }

  static RatelDiagnostic _report(
    List<(ScannedProvider, ScannedDependency)> loop,
  ) {
    final (first, parameter) = loop.first;
    final names = [
      for (final (provider, _) in loop) provider.name,
      first.name,
    ];
    return ElementDiagnostics.at(
      parameter.element,
      DiagnosticCodes.dependencyCycle,
      'Ratel cannot build ${first.name}, because its constructor leads back '
      'to it: ${names.join(' -> ')}. Make one of these parameters nullable, '
      'which leaves it null, or build one of these classes yourself and '
      'register it in Bindings.dependencies(), for example with '
      'Injector().put<${first.name}>(() => ...).',
    );
  }
}
