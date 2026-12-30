import '../analysis/json_types.dart';
import '../model/scanned_dto.dart';
import '../model/scanned_inspection.dart';
import 'dart_literal.dart';
import 'import_allocator.dart';
import 'inspection_emitter.dart';
import 'json_decoder_emitter.dart';
import 'json_expression_emitter.dart';
import 'name_allocator.dart';
import 'type_emitter.dart';

final class JsonCodecEmitter {
  JsonCodecEmitter({required TypeEmitter types, required NameAllocator names})
      : _types = types,
        _names = names;

  final TypeEmitter _types;
  final NameAllocator _names;
  final Map<String, String> _encoders = {};
  final Map<String, String> _decoders = {};

  static const _r = ImportAllocator.runtimePrefix;

  String emit(
    List<ScannedDto> dtos,
    List<ScannedInspection> inspections,
    List<String> members,
  ) {
    for (final dto in dtos) {
      final key = JsonTypes.key(dto.type);
      final words = JsonTypes.words(dto.type);
      _encoders[key] = _names.allocate([...words, 'ToJson']);
      if (dto.decoding != null || dto.usesFromJson) {
        _decoders[key] = _names.allocate([...words, 'FromJson']);
      }
    }
    final checks = InspectionEmitter(
      types: _types,
      names: _names,
      inspections: inspections,
    );
    final decoding = JsonDecoderEmitter(
      types: _types,
      expressions: _expressions(),
      inspections: checks,
    );
    final definitions = StringBuffer();
    for (final dto in dtos) {
      final key = JsonTypes.key(dto.type);
      final type = _types.nonNullable(dto.type);
      final encoder = _encoders[key] ?? '';
      final decoder = _decoders[key];
      members.add(_encoder(dto, type, encoder));
      if (decoder != null) members.add(decoding.emit(dto, decoder));
      definitions
        ..writeln('      $_r.JsonCodecDefinition<$type>(')
        ..writeln('        encode: $encoder,');
      if (decoder != null) definitions.writeln('        decode: $decoder,');
      definitions.writeln('      ),');
    }
    members.addAll(checks.emit());
    return definitions.toString();
  }

  String _encoder(ScannedDto dto, String type, String name) {
    if (dto.usesToJson) {
      return '  static Object? $name($type value) => value.toJson();\n';
    }
    final expressions = _expressions();
    final entries = StringBuffer();
    for (final property in dto.properties) {
      final value = expressions.encode(property.type, 'value.${property.name}');
      entries.writeln('        ${DartLiteral.string(property.name)}: $value,');
    }
    return '  static Map<String, Object?> $name($type value) =>\n'
        '      <String, Object?>{\n'
        '$entries'
        '      };\n';
  }

  JsonExpressionEmitter _expressions() => JsonExpressionEmitter(
        types: _types,
        encoders: _encoders,
        decoders: _decoders,
      );
}
