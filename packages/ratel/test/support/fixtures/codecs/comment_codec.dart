import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';

import '../models/comment.dart';

abstract final class CommentCodec {
  static const definition = JsonCodecDefinition<Comment>(
    encode: _encode,
    decode: _decode,
  );

  static Map<String, Object?> _encode(Comment value) => {'text': value.text};

  static Comment? _decode(JsonFields fields) {
    final text = fields.required(
      'text',
      JsonValues.string,
      constraints: const [NotBlank()],
    );
    final replies = fields.defaulted(
      'replies',
      JsonValues.list(JsonValues.object(_decode)),
      const <Comment>[],
    );
    final parent = fields.optional('parent', JsonValues.object(_decode));
    if (fields.hasErrors) return null;
    if (text == 'refused') throw ArgumentError.value(text, 'text');
    return Comment(text!, replies: replies!, parent: parent);
  }
}
