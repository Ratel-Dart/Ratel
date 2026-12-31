import 'injection_scope.dart';
import 'injector.dart';

final class InjectionContainer {
  InjectionContainer._(this._injector);

  factory InjectionContainer.of(Injector injector) =>
      _known[injector] ??= InjectionContainer._(injector);

  static final Expando<InjectionContainer> _known = Expando();

  final Injector _injector;
  final List<InjectionScope> live = [];
  final List<InjectionScope> stopped = [];

  late final InjectionScope root = InjectionScope(_injector, this);

  InjectionScope get newest => live.lastOrNull ?? stopped.lastOrNull ?? root;

  InjectionScope get running =>
      live.lastWhere((server) => server.isServing, orElse: () => newest);

  Iterable<InjectionScope> get scopes => [root, ...live, ...stopped];

  void attach(InjectionScope server) {
    live.where((other) => other.isAbandoned).toList().forEach(retire);
    if (!live.contains(server)) live.add(server);
    if (stopped.isEmpty) return;
    stopped.clear();
    root.forgetServers();
  }

  void retire(InjectionScope server) {
    if (live.remove(server)) stopped.add(server);
  }

  void detach(InjectionScope server) {
    live.remove(server);
    stopped.remove(server);
  }
}
