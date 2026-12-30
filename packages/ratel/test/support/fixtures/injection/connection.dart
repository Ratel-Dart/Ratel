class Connection {
  bool isOpen = false;

  Future<void> open() async => isOpen = true;

  Future<void> close() async => isOpen = false;

  String query() => isOpen ? 'row' : throw StateError('not connected');
}
