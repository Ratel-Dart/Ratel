import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

abstract final class ConstructorQueries {
  static List<ConstructorElement> settingMembers(InterfaceType type) => [
        for (final constructor in type.constructors)
          if (constructor.name == 'new' || !constructor.isFactory) constructor,
      ];

  static Set<ConstructorElement> runBy(Iterable<ConstructorElement> starts) {
    final reached = <ConstructorElement>{};
    for (final start in starts) {
      ConstructorElement? current = start.baseElement;
      while (current != null && reached.add(current)) {
        current = (current.redirectedConstructor ?? current.superConstructor)
            ?.baseElement;
      }
    }
    return reached;
  }
}
