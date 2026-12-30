import 'inspection.dart';

typedef ValueCheck<T extends Object> = void Function(
  T value,
  Inspection inspection,
);
