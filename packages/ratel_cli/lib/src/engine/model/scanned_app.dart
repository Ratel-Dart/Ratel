import 'scanned_controller.dart';
import 'scanned_dto.dart';
import 'scanned_entity.dart';
import 'scanned_inspection.dart';
import 'scanned_provider.dart';

final class ScannedApp {
  const ScannedApp({
    this.controllers = const [],
    this.dtos = const [],
    this.inspections = const [],
    this.entities = const [],
    this.providers = const [],
  });

  final List<ScannedController> controllers;
  final List<ScannedDto> dtos;
  final List<ScannedInspection> inspections;
  final List<ScannedEntity> entities;
  final List<ScannedProvider> providers;
}
