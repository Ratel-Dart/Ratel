import 'dependency_lookup.dart';
import 'injected_type.dart';

final class Registration {
  Registration(this.type, this._create, {this.owner}) : order = _created++;

  Registration._renewing(Registration other)
      : type = other.type,
        owner = other.owner,
        order = other.order,
        _create = other._create;

  static int _created = 0;

  final InjectedType<Object?> type;
  final Object? owner;
  final int order;
  final Object? Function() _create;
  final List<DependencyLookup> lookups = [];

  Object? _instance;
  bool _isBuilt = false;

  bool get isBuilt => _isBuilt;

  Object? get instance => _instance;

  Object? build() {
    lookups.clear();
    _instance = _create();
    _isBuilt = true;
    return _instance;
  }

  Registration renewed() => Registration._renewing(this);
}
