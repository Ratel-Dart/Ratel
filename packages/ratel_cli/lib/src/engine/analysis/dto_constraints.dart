import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/scanned_constraint.dart';
import '../model/scanned_field.dart';
import 'constraint_annotations.dart';
import 'construction_planner.dart';
import 'constructor_queries.dart';
import 'element_queries.dart';

abstract final class DtoConstraints {
  static Map<String, List<ScannedConstraint>> of(
    InterfaceType type,
    List<ScannedField> properties,
    List<ConstructorElement> constructors,
  ) {
    final carriers = <String, List<Element>>{};
    for (final level in ElementQueries.ancestry(type)) {
      for (final member in _members(level.element)) {
        (carriers[member.name ?? ''] ??= []).add(member);
      }
    }
    final byName = _byName(properties);
    for (final constructor in ConstructorQueries.runBy(constructors)) {
      for (final parameter in constructor.formalParameters) {
        (carriers[_target(parameter, byName)] ??= []).add(parameter);
      }
    }
    return {
      for (final MapEntry(key: name, value: elements) in carriers.entries)
        if (ConstraintAnnotations.on(elements) case final found
            when found.isNotEmpty)
          name: found,
    };
  }

  static List<ScannedConstraint> strays(
    InterfaceType type,
    List<ScannedField> properties,
    List<ConstructorElement> constructors,
    Map<String, List<ScannedConstraint>> checked,
  ) {
    final byName = _byName(properties);
    final run = ConstructorQueries.runBy(constructors);
    return [
      for (final constructor in type.element.constructors)
        if (!run.contains(constructor))
          for (final parameter in constructor.formalParameters)
            for (final constraint in ConstraintAnnotations.on([parameter]))
              if (!(checked[_target(parameter, byName)] ?? const [])
                  .any((known) => known.value == constraint.value))
                constraint,
    ];
  }

  static Map<String, ScannedField> _byName(List<ScannedField> properties) =>
      {for (final property in properties) property.name: property};

  static String _target(
    FormalParameterElement parameter,
    Map<String, ScannedField> properties,
  ) =>
      ConstructionPlanner.propertyOf(parameter, properties) ??
      parameter.name ??
      '';

  static Iterable<Element> _members(InterfaceElement element) => [
        for (final field in element.fields)
          if (field.isOriginDeclaration ||
              field.isOriginDeclaringFormalParameter) ...[
            field,
            if (field.declaringFormalParameter case final parameter?) parameter,
          ],
        for (final getter in element.getters)
          if (getter.isOriginDeclaration) getter,
        for (final setter in element.setters)
          if (setter.isOriginDeclaration) setter,
      ];
}
