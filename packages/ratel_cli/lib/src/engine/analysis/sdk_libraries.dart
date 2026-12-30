abstract final class SdkLibraries {
  static const _internal = {
    'BytesBuilder': 'dart:typed_data',
    'DoubleLinkedQueueEntry': 'dart:collection',
    'HttpStatus': 'dart:io',
  };

  static String? importOf(Uri library, String? name) {
    final uri = library.toString();
    if (!uri.startsWith('dart:_')) return uri;
    if (uri == 'dart:_http') return 'dart:io';
    return uri == 'dart:_internal' ? _internal[name] : null;
  }
}
