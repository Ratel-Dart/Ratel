import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../model/scanned_constraint.dart';
import '../model/scanned_field.dart';
import 'constraint_annotations.dart';
import 'construction_planner.dart';
import 'element_queries.dart';

abstract final class DtoConstraints {
  static Map<String, List<ScannedConstraint>> of(
    InterfaceType type,
    List<ScannedField> properties,
  ) {
    final carriers = <String, List<Element>>{};
    for (final level in ElementQueries.ancestry(type)) {
      for (final member in _members(level.element)) {
        (carriers[member.name ?? ''] ??= []).add(member);
      }
    }
    final byName = {for (final property in properties) property.name: property};
    final constructor = ConstructionPlanner.constructorOf(type);
    for (final parameter
        in constructor?.formalParameters ?? const <FormalParameterElement>[]) {
      final name = ConstructionPlanner.propertyOf(parameter, byName) ??
          parameter.name ??
          '';
      (carriers[name] ??= []).addAll(_origins(parameter));
    }
    return {
      for (final MapEntry(key: name, value: elements) in carriers.entries)
        if (ConstraintAnnotations.on(elements) case final found
            when found.isNotEmpty)
          name: found,
    };
  }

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

  static Iterable<Element> _origins(FormalParameterElement parameter) sync* {
    FormalParameterElement? current = parameter;
    while (current != null) {
      yield current;
      current = current is SuperFormalParameterElement
          ? current.superConstructorParameter
          : null;
    }
  }
}
