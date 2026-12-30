import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/scanned_field.dart';
import '../model/scanned_inspection.dart';
import 'constraint_collector.dart';
import 'constructor_queries.dart';
import 'dto_constraints.dart';
import 'dto_reporter.dart';
import 'element_queries.dart';
import 'json_types.dart';
import 'nested_types.dart';

final class InspectionCollector {
  InspectionCollector(this._reporter, this._constraints);

  final DtoReporter _reporter;
  final ConstraintCollector _constraints;
  final Map<String, ScannedInspection> _found = {};
  final Map<String, void Function()> _reportPrivate = {};

  void inspect(InterfaceType type, List<String> path, Element anchor) {
    final key = JsonTypes.key(type);
    if (_found.containsKey(key)) return;
    final properties = ElementQueries.readable(type);
    final constructors = ConstructorQueries.settingMembers(type);
    final nested = _nested(properties, constructors);
    final contents = NestedTypes.contentsOf(type);
    _found[key] = ScannedInspection(
      type: type,
      constraints: _constraints.collect(type, properties, constructors, path, {
        for (final property in properties) property.name: property.type,
      }),
      nested: nested,
      contents: contents,
    );
    if (!JsonTypes.isPublic(type)) {
      _reportPrivate[key] = () => _reporter.privateType(
            anchor,
            path,
            type.getDisplayString(),
            key,
          );
    }
    final owner = '${type.element.name}';
    if (contents != null) {
      _follow(contents, [...path, owner], type.element, '$key[]');
    }
    for (final field in nested) {
      final at = [...path, '$owner.${field.name}'];
      _follow(field.type, at, field.element, '$key.${field.name}');
    }
  }

  void _follow(
    DartType type,
    List<String> path,
    Element anchor,
    String subject,
  ) {
    final dto = NestedTypes.dtoIn(type);
    if (dto == null) return;
    if (!JsonTypes.grows(dto)) {
      inspect(dto, path, anchor);
    } else if (_isConstrained(dto)) {
      _reporter.growingType(dto, path, anchor, subject);
    }
  }

  List<ScannedInspection> collected() {
    final needed = _needed();
    for (final key in needed) {
      _reportPrivate[key]?.call();
    }
    return [
      for (final MapEntry(:key, value: found) in _found.entries)
        if (needed.contains(key))
          ScannedInspection(
            type: found.type,
            constraints: found.constraints,
            nested: [
              for (final field in found.nested)
                if (needed.contains(_dtoKey(field.type))) field,
            ],
            contents: needed.contains(_dtoKey(found.contents))
                ? found.contents
                : null,
          ),
    ];
  }

  Set<String> _needed() {
    final needed = {
      for (final MapEntry(:key, value: found) in _found.entries)
        if (found.constraints.isNotEmpty) key,
    };
    var before = -1;
    while (before != needed.length) {
      before = needed.length;
      for (final MapEntry(:key, value: found) in _found.entries) {
        final held = [
          found.contents,
          for (final field in found.nested) field.type,
        ];
        if (held.map(_dtoKey).any(needed.contains)) needed.add(key);
      }
    }
    return needed;
  }

  static List<ScannedField> _nested(
    List<ScannedField> properties,
    List<ConstructorElement> constructors,
  ) {
    final parameters = {
      for (final constructor in constructors)
        for (final parameter in constructor.formalParameters) parameter.name,
    };
    return [
      for (final property in properties)
        if (_isStored(property.element, parameters) &&
            NestedTypes.dtoIn(property.type) != null)
          property,
    ];
  }

  static bool _isStored(Element element, Set<String?> parameters) =>
      switch (element) {
        FieldElement() => !element.isLate || !element.hasInitializer,
        GetterElement() =>
          element.isAbstract || parameters.contains(element.name),
        _ => false,
      };

  static bool _isConstrained(InterfaceType dto) => DtoConstraints.of(
        dto,
        ElementQueries.readable(dto),
        ConstructorQueries.settingMembers(dto),
      ).isNotEmpty;

  static String? _dtoKey(DartType? type) {
    final dto = type == null ? null : NestedTypes.dtoIn(type);
    return dto == null ? null : JsonTypes.key(dto);
  }
}
