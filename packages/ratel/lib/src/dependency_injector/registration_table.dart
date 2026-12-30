import 'injected_type.dart';
import 'registration.dart';

final class RegistrationTable {
  RegistrationTable(Iterable<Registration> registrations) {
    addAll(registrations);
  }

  final List<Registration> _all = [];
  Map<InjectedType<Object?>, Registration> _current = const {};

  List<Registration> get all => List.of(_all);

  Registration? operator [](InjectedType<Object?> type) => _current[type];

  List<Registration> fitting(InjectedType<Object?> type) {
    final exact = _current[type];
    if (exact != null) return [exact];
    return [
      for (final registration in _current.values)
        if (type.accepts(registration.type)) registration,
    ];
  }

  void add(Registration registration) {
    _all.removeWhere(
      (other) =>
          other.type == registration.type && other.owner == registration.owner,
    );
    addAll([registration]);
  }

  void addAll(Iterable<Registration> registrations) {
    _all
      ..addAll(registrations)
      ..sort((a, b) => a.order.compareTo(b.order));
    _index();
  }

  void renew(Set<Registration> registrations) {
    for (final (index, registration) in _all.indexed) {
      if (registrations.contains(registration)) {
        _all[index] = registration.renewed();
      }
    }
    _index();
  }

  void clear() {
    _all.clear();
    _index();
  }

  void _index() {
    _current = {
      for (final registration in _all) registration.type: registration,
    };
  }
}
