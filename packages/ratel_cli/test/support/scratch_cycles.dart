abstract final class ScratchCycles {
  static const services = {
    'lib/services.dart': '''
class Orders {
  Orders(this.invoices);

  final Invoices invoices;
}

class Invoices {
  Invoices({required this.payments, this.archive});

  final Payments payments;
  final Archive? archive;
}

class Payments {
  Payments(this.orders);

  final Orders orders;
}

class Archive {
  Archive(this.invoices);

  final Invoices invoices;
}

class Node {
  Node(this.parent);

  final Node parent;
}

class Tree {
  Tree(Node this.node) : size = 1;

  const Tree.empty()
      : node = null,
        size = 0;

  final Node? node;
  final int size;
}

class FakePayments implements Payments {
  @override
  Orders get orders => throw UnimplementedError();
}
''',
    'lib/orders_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'services.dart';

@Controller('/orders')
class OrdersController {
  OrdersController(this.orders);

  final Orders orders;

  @Get('/')
  Future<String> list() async => '';
}
''',
    'bin/server.dart': '''
void main() {}
''',
  };

  static const selfReference = {
    'lib/node_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'services.dart';

@Controller('/nodes')
class NodeController {
  NodeController(this.node);

  final Node node;

  @Get('/')
  Future<String> list() async => '';
}
''',
  };

  static const optionalReference = {
    'lib/node_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'services.dart';

@Controller('/nodes')
class NodeController {
  NodeController({this.node});

  final Node? node;

  @Get('/')
  Future<String> list() async => '';
}
''',
  };

  static const unusedLoop = {
    'lib/tree_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'services.dart';

@Controller('/trees')
class TreeController {
  TreeController(this.tree, {this.spare = const Tree.empty()});

  final Tree tree;
  final Tree spare;

  @Get('/')
  Future<int> size() async => tree.size + spare.size;
}
''',
  };

  static const helper = '''
  void register<T extends Payments>(T Function() factory) =>
      Injector().put(factory);
''';

  static Map<String, String> bindings(
    String registration, {
    String members = '',
  }) =>
      {
        'lib/bindings.dart': '''
import 'package:ratel/ratel.dart';

import 'services.dart';

class AppBindings extends Bindings {
  @override
  void dependencies() {
    $registration
  }

$members}

class Shelf {
  void put<T>(T Function() factory) {}
}
''',
      };
}
