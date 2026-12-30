import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:path/path.dart' as p;

import '../project/project_runtimes.dart';
import 'analysis/controller_scanner.dart';
import 'analysis/dependency_cycles.dart';
import 'analysis/dto_collector.dart';
import 'analysis/entity_scanner.dart';
import 'analysis/entry_signature_reader.dart';
import 'analysis/import_conditions.dart';
import 'analysis/include_checks.dart';
import 'analysis/injector_uses.dart';
import 'analysis/provider_scanner.dart';
import 'analysis/repository_checks.dart';
import 'diagnostics/diagnostic_codes.dart';
import 'diagnostics/diagnostic_severity.dart';
import 'diagnostics/ratel_diagnostic.dart';
import 'emit/dev_watchdog_emitter.dart';
import 'emit/entity_manifest_emitter.dart';
import 'emit/entry_emitter.dart';
import 'emit/import_uris.dart';
import 'emit/manifest_emitter.dart';
import 'generated_file.dart';
import 'generation_result.dart';
import 'model/dto_scan.dart';
import 'model/entry_signature.dart';
import 'model/generation_mode.dart';
import 'model/scanned_app.dart';
import 'model/scanned_controller.dart';
import 'model/scanned_entity.dart';
import 'model/scanned_provider.dart';
import 'project_analyzer.dart';
import 'scan_scope.dart';

final class GenerationRun {
  GenerationRun({
    required this.analyzer,
    required this.packageName,
    required this.runtimes,
    String? entrypoint,
  }) : entrypoint =
            entrypoint == null ? null : p.normalize(p.absolute(entrypoint));

  final ProjectAnalyzer analyzer;
  final String packageName;
  final ProjectRuntimes runtimes;
  final String? entrypoint;

  String get root => analyzer.root;

  GenerationMode get mode => analyzer.mode;

  String get outputDirectory => p.join(root, '.dart_tool', 'ratel', mode.name);

  String get entryFileName =>
      '${p.basenameWithoutExtension(entrypoint ?? 'main')}.dart';

  String get entryPath => p.join(outputDirectory, entryFileName);

  Future<GenerationResult> run() async {
    final diagnostics = <RatelDiagnostic>[];
    final resolved = await _libraries();
    final libraries = [for (final library in resolved) library.element];
    final controllers = <ScannedController>[
      if (runtimes.framework)
        for (final library in libraries)
          ...ControllerScanner.scan(library, diagnostics),
    ];
    final entities = <ScannedEntity>[];
    if (runtimes.orm) {
      entities.addAll(EntityScanner.scan(libraries, diagnostics));
      RepositoryChecks.check(libraries, entities, diagnostics);
      IncludeChecks.check(resolved, entities, diagnostics);
    }
    final scan = runtimes.framework
        ? DtoCollector.collect(controllers, diagnostics)
        : const DtoScan();
    final roots = [
      for (final controller in controllers) controller.element.thisType,
      if (runtimes.framework)
        ...InjectorUses.scan([
          for (final library in resolved)
            for (final unit in library.units) unit.unit,
        ]).requested,
    ];
    final providers = ProviderScanner.scan(
      controllers,
      roots: roots,
      isLocal: _isProjectLocal,
    );
    diagnostics.addAll(await _cycles(roots, providers));
    final app = ScannedApp(
      controllers: controllers,
      dtos: scan.dtos,
      inspections: scan.inspections,
      entities: entities,
      providers: providers,
    );

    final entry = entrypoint;
    EntrySignature? signature;
    final checked = [...libraries];
    if (entry != null) {
      final result = await analyzer.session.getResolvedLibrary(entry);
      if (result is ResolvedLibraryResult) {
        checked.add(result.element);
        signature = EntrySignatureReader.read(result.element, diagnostics);
      }
    }
    diagnostics.addAll(await _analyzerErrors(checked));

    if (runtimes.framework && app.controllers.isEmpty) {
      diagnostics.add(RatelDiagnostic(
        code: DiagnosticCodes.noControllers,
        message: 'No @Controller classes were found in lib/ or next to the '
            'entrypoint.',
        path: root,
        line: 1,
        column: 1,
        severity: DiagnosticSeverity.warning,
      ));
    }

    if (diagnostics.any((diagnostic) => diagnostic.isError)) {
      return GenerationResult(
          app: app, files: const [], diagnostics: diagnostics);
    }

    final uris = ImportUris(outputDirectory);
    final files = [
      if (runtimes.framework)
        GeneratedFile(
          ManifestEmitter.file,
          ManifestEmitter(uris, entities: runtimes.orm).emit(app),
        ),
      if (runtimes.orm)
        GeneratedFile(
          EntityManifestEmitter.file,
          EntityManifestEmitter(uris).emit(app.entities),
        ),
      if (entry != null && signature != null && mode != GenerationMode.test)
        GeneratedFile(
          entryFileName,
          EntryEmitter.emit(
            entrypointImport: _importFor(entry, uris),
            signature: signature,
            runtimes: runtimes,
            watchdog: mode == GenerationMode.dev,
          ),
        ),
      if (mode == GenerationMode.dev)
        GeneratedFile(DevWatchdogEmitter.file, DevWatchdogEmitter.emit()),
    ];
    return GenerationResult(app: app, files: files, diagnostics: diagnostics);
  }

  Future<List<RatelDiagnostic>> _cycles(
    List<InterfaceType> roots,
    List<ScannedProvider> providers,
  ) async {
    if (DependencyCycles.find(roots, providers).isEmpty) return const [];
    final uses = InjectorUses.scan(await _projectUnits());
    return DependencyCycles.find(roots, [
      for (final provider in providers)
        if (!uses.registers(provider.type)) provider,
    ]);
  }

  Future<List<CompilationUnit>> _projectUnits() async {
    final units = <CompilationUnit>[];
    for (final path in ScanScope.project(root)) {
      final result = await analyzer.session.getResolvedUnit(path);
      if (result is ResolvedUnitResult) units.add(result.unit);
    }
    return units;
  }

  Future<List<ResolvedLibraryResult>> _libraries() async {
    final libraries = <ResolvedLibraryResult>[];
    for (final path in ScanScope.files(root, entrypoint: entrypoint)) {
      final result = await analyzer.session.getResolvedLibrary(path);
      if (result is ResolvedLibraryResult) libraries.add(result);
    }
    return libraries;
  }

  String _importFor(String path, ImportUris uris) {
    final lib = p.join(root, 'lib');
    if (p.isWithin(lib, path)) {
      final inside = p.url.joinAll(p.split(p.relative(path, from: lib)));
      return 'package:$packageName/$inside';
    }
    return uris.relativeFile(path);
  }

  Future<List<RatelDiagnostic>> _analyzerErrors(
    List<LibraryElement> roots,
  ) async {
    final seen = <String>{};
    final queue = [...roots];
    final errors = <RatelDiagnostic>[];
    while (queue.isNotEmpty) {
      final library = queue.removeLast();
      if (!_isProjectLocal(library.uri)) continue;
      final path = library.firstFragment.source.fullName;
      if (!seen.add(path)) continue;
      for (final fragment in library.fragments) {
        for (final import in fragment.libraryImports) {
          final imported = import.importedLibrary;
          if (imported != null) queue.add(imported);
        }
        for (final export in fragment.libraryExports) {
          final exported = export.exportedLibrary;
          if (exported != null) queue.add(exported);
        }
      }
      final result = await analyzer.session.getResolvedLibrary(path);
      if (result is! ResolvedLibraryResult) continue;
      for (final unit in result.units) {
        errors.addAll(ImportConditions.check(unit));
        for (final diagnostic in unit.diagnostics) {
          if (diagnostic.severity != Severity.error) continue;
          final location = unit.lineInfo.getLocation(diagnostic.offset);
          errors.add(RatelDiagnostic(
            code: diagnostic.diagnosticCode.lowerCaseName,
            message: _explained(diagnostic),
            path: unit.path,
            line: location.lineNumber,
            column: location.columnNumber,
          ));
        }
      }
    }
    return errors;
  }

  static String _explained(Diagnostic diagnostic) {
    final message = diagnostic.message;
    if (message.contains("'RatelHandler'")) {
      return '$message RatelHandler was removed: annotate the class with '
          '@Controller() instead of extending it.';
    }
    if (message.contains("'Json'") &&
        diagnostic.diagnosticCode.isUnresolvedIdentifier) {
      return '$message @Json was removed: Ratel generates JSON codecs from '
          'route signatures; delete the annotation.';
    }
    if (message.contains("'RatelRepository'") &&
        diagnostic.diagnosticCode.lowerCaseName
            .startsWith('wrong_number_of_type_arguments')) {
      return '$message RatelRepository now takes <T, ID>, e.g. '
          'RatelRepository<User, int>; rows are mapped from @Entity.';
    }
    return message;
  }

  bool _isProjectLocal(Uri uri) {
    if (uri.isScheme('package')) {
      return uri.pathSegments.isNotEmpty &&
          uri.pathSegments.first == packageName;
    }
    if (uri.isScheme('file')) return p.isWithin(root, uri.toFilePath());
    return false;
  }
}
