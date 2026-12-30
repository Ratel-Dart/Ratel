abstract final class CallEmitter {
  static const _lineLength = 80;

  static String emit(
    String target,
    List<String> arguments, {
    required int indent,
    required int reserved,
  }) {
    final line = '$target(${arguments.join(', ')})';
    if (indent + reserved + line.length <= _lineLength) return line;
    final margin = ' ' * indent;
    final lines = [for (final argument in arguments) '$margin  $argument,\n'];
    return '$target(\n${lines.join()}$margin)';
  }
}
