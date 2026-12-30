import 'package:kitchen_sink_app/cluster/kitchen_node.dart';
import 'package:ratel/ratel.dart';

Future<void> main(List<String> args) =>
    RatelCluster.run(KitchenNode.start, isolates: 2, args: args);
