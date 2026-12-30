import 'package:ratel/ratel.dart';

import 'models/sailor_greeter.dart';

class KitchenBindings extends Bindings {
  @override
  void dependencies() => Injector().put(() => const SailorGreeter());
}
