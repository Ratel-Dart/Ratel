import 'package:analyzer/dart/element/element.dart';

import 'scanned_route.dart';
import 'scanned_socket.dart';

final class ScannedController {
  const ScannedController({
    required this.element,
    required this.takesNoArguments,
    required this.routes,
    required this.sockets,
  });

  final ClassElement element;
  final bool takesNoArguments;
  final List<ScannedRoute> routes;
  final List<ScannedSocket> sockets;
}
