import 'package:analyzer/dart/element/element.dart';

abstract final class EntityAdvice {
  static String? annotate(
    InterfaceElement element,
    Set<LibraryElement> project,
  ) {
    final concrete = element is ClassElement &&
        !element.isAbstract &&
        !element.isSealed &&
        element.typeParameters.isEmpty;
    if (!concrete || !project.contains(element.library)) return null;
    return 'Annotate ${element.name} with @Entity() and mark its primary '
        'key with @Id()';
  }

  static String move(InterfaceElement element) =>
      'Ratel generates entity mappers only for the classes in lib/ and next '
      'to the entrypoint, so move ${element.name} into this project';
}
