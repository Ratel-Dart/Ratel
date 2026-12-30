import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/scanned_field.dart';
import '../model/scanned_inspection.dart';
import 'constraint_collector.dart';
import 'construction_planner.dart';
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
    final nested = _nested(type, properties);
    _found[key] = ScannedInspection(
      type: type,
      constraints: _constraints.collect(type, properties, path, {
        for (final property in properties) property.name: property.type,
      }),
      nested: nested,
    );
    if (!JsonTypes.isPublic(type)) {
      _reportPrivate[key] = () => _reporter.privateType(
            anchor,
            path,
            type.getDisplayString(),
            key,
          );
    }
    for (final field in nested) {
      final dto = NestedTypes.dtoIn(field.type);
      if (dto == null) continue;
      final at = [...path, '${type.element.name}.${field.name}'];
      if (!JsonTypes.grows(dto)) {
        inspect(dto, at, field.element);
      } else if (_isConstrained(dto)) {
        _reporter.growingType(dto, at, field.element, '$key.${field.name}');
      }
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
                if (needed.contains(_dtoKey(field))) field,
            ],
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
        if (found.nested.map(_dtoKey).any(needed.contains)) needed.add(key);
      }
    }
    return needed;
  }

  static List<ScannedField> _nested(
    InterfaceType type,
    List<ScannedField> properties,
  ) {
    final parameters = {
      for (final parameter
          in ConstructionPlanner.constructorOf(type)?.formalParameters ??
              const <FormalParameterElement>[])
        parameter.name,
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

  static bool _isConstrained(InterfaceType dto) =>
      DtoConstraints.of(dto, ElementQueries.readable(dto)).isNotEmpty;

  static String? _dtoKey(ScannedField field) =>
      switch (NestedTypes.dtoIn(field.type)) {
        null => null,
        final dto => JsonTypes.key(dto),
      };
}
