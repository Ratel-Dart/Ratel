import 'package:ratel/runtime.dart';

abstract final class Readings {
  static T? of<T extends Object>(JsonReader<T> read, Object? json) {
    final report = FieldReport();
    final value = read(json, report);
    report.verify();
    return value;
  }
}
