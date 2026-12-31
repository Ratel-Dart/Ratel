import '../validation/constraint.dart';
import 'parameter_location.dart';

class RouteParameter {
  final String name;

  final ParameterLocation location;

  final Type type;

  final bool isRequired;

  final List<Constraint> constraints;

  final List<Enum> enumValues;

  const RouteParameter({
    required this.name,
    required this.location,
    required this.type,
    this.isRequired = false,
    this.constraints = const [],
    this.enumValues = const [],
  });
}
