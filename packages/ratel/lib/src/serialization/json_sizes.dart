import '../validation/constraint.dart';
import '../validation/field_report.dart';
import '../validation/size.dart';
import 'json_reader.dart';

abstract final class JsonSizes {
  static void check(
    Object? json,
    JsonReader<Object> read,
    List<Constraint> constraints,
    FieldReport report,
  ) {
    final sizes = constraints.whereType<Size>();
    if (sizes.isEmpty) return;
    final isSet = read is JsonReader<Set<Object?>>;
    final length = switch (json) {
      List() when read is JsonReader<Iterable<Object?>> => json.length,
      Map() when read is JsonReader<Map<Object?, Object?>> => json.length,
      _ => null,
    };
    if (length == null) return;
    report.check(json, [
      for (final size in sizes)
        if (!isSet || length < size.min) size,
    ]);
  }
}
