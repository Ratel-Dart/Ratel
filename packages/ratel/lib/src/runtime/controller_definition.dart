import '../binding/route_binder.dart';
import '../dependency_injector/injected_type.dart';
import 'dependency_definition.dart';
import 'instance_provider.dart';
import 'route_definition.dart';
import 'socket_definition.dart';

final class ControllerDefinition<C extends Object>
    implements InstanceProvider<C> {
  const ControllerDefinition({
    this.create,
    this.routes = const [],
    this.sockets = const [],
  });

  final C Function()? create;
  final List<RouteDefinition<C>> routes;
  final List<SocketDefinition<C>> sockets;

  @override
  InjectedType<C> get type => InjectedType<C>();

  @override
  String? get obstacle => null;

  @override
  List<DependencyDefinition<Object?>> get dependencies => const [];

  @override
  C build(List<Object?> arguments) => create!();

  void bindWith(RouteBinder binder) => binder.bind<C>(this);
}
