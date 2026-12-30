import '../validation/field_report.dart';

typedef JsonReader<T extends Object> = T? Function(
  Object? json,
  FieldReport report,
);
