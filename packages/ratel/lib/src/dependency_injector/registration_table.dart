import 'injected_type.dart';
import 'registration.dart';

final class RegistrationTable {
  RegistrationTable({
    this.shared = const [],
    this.bound = const [],
    this.server,
  });

  final List<Registration> shared;
  final List<List<Registration>> bound;
  final List<Registration>? server;

  late final Set<Registration> _all = {
    ...shared,
    for (final registrations in bound) ...registrations,
  };

  late final List<Map<InjectedType<Object?>, Registration>> _tiers = [
    _latest(server == null ? _all : [...shared, ...?server]),
    if (server != null) _latest(_all),
  ];

  bool contains(Registration registration) => _all.contains(registration);

  Registration? operator [](InjectedType<Object?> type) =>
      _tiers.map((tier) => tier[type]).nonNulls.firstOrNull;

  List<Registration> fitting(InjectedType<Object?> type) {
    for (final tier in _tiers) {
      final exact = tier[type];
      if (exact != null) return [exact];
      final subtypes = [
        for (final registration in tier.values)
          if (type.accepts(registration.type)) registration,
      ];
      if (subtypes.isNotEmpty) return subtypes;
    }
    return const [];
  }

  static Map<InjectedType<Object?>, Registration> _latest(
    Iterable<Registration> registrations,
  ) {
    final latest = <InjectedType<Object?>, Registration>{};
    for (final registration in registrations) {
      final known = latest[registration.type];
      if (known == null || known.order <= registration.order) {
        latest[registration.type] = registration;
      }
    }
    return latest;
  }
}
