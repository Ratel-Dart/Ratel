import 'scanned_dto.dart';
import 'scanned_inspection.dart';

final class DtoScan {
  const DtoScan({this.dtos = const [], this.inspections = const []});

  final List<ScannedDto> dtos;
  final List<ScannedInspection> inspections;
}
