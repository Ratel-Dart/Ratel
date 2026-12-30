abstract final class UnsetMember {
  static bool isCausedBy(Object error) =>
      error is Error && '$error'.startsWith('LateInitializationError');
}
