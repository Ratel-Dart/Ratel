import 'package:ratel/ratel.dart';
import 'package:ratel_orm/ratel_orm.dart';

class OrmAppBindings extends Bindings {
  OrmAppBindings(this.driver);

  final RatelDriver driver;

  @override
  void dependencies() => Injector().put<RatelDriver>(() => driver);
}
