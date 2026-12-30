import 'dart:async';

import 'package:ratel/ratel.dart';

import 'connection.dart';

class ConnectionAudit {
  ConnectionAudit() {
    _requests.stream.listen((_) => used.add(Injector().get<Connection>()));
  }

  final StreamController<void> _requests = StreamController(sync: true);
  final List<Connection> used = [];

  void record() => _requests.add(null);
}
