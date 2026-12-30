import 'package:analyzer/dart/element/type.dart';

import '../model/scanned_dependency.dart';
import '../model/scanned_provider.dart';
import 'call_emitter.dart';
import 'constant_emitter.dart';
import 'dart_literal.dart';
import 'import_allocator.dart';
import 'name_allocator.dart';
import 'type_emitter.dart';

final class ProviderEmitter {
  ProviderEmitter({
    required TypeEmitter types,
    required NameAllocator names,
    required List<String> members,
  })  : _types = types,
        _names = names,
        _members = members;

  final TypeEmitter _types;
  final NameAllocator _names;
  final List<String> _members;

  static const _r = ImportAllocator.runtimePrefix;

  String emit(List<ScannedProvider> providers) =>
      providers.map(_provider).join();

  String _provider(ScannedProvider provider) {
    final type = _types.nonNullable(provider.type);
    final obstacle = provider.obstacle;
    if (obstacle != null) {
      return '      $_r.ProviderDefinition<$type>.unavailable(\n'
          '        ${DartLiteral.string(obstacle)},\n'
          '      ),\n';
    }
    final injected = [
      for (final dependency in provider.dependencies)
        if (dependency.isInjected) dependency,
    ];
    final buffer = StringBuffer()
      ..writeln('      $_r.ProviderDefinition<$type>(')
      ..writeln('        create: ${_factory(provider, type)},');
    if (injected.isNotEmpty) {
      buffer
        ..writeln('        dependencies: [')
        ..writeAll(injected.map(_dependency))
        ..writeln('        ],');
    }
    buffer.writeln('      ),');
    return buffer.toString();
  }

  String _dependency(ScannedDependency dependency) {
    final value = dependency.defaultValue;
    final call = CallEmitter.emit(
      '$_r.DependencyDefinition<${_type(dependency)}>',
      [
        if (value != null)
          'defaultValue: '
              '${ConstantEmitter.emit(value, _types.emit, isConst: false)}'
        else if (dependency.element.isOptional)
          'isOptional: true',
      ],
      indent: 10,
      reserved: 1,
    );
    return '          $call,\n';
  }

  String _factory(ScannedProvider provider, String type) {
    final name = _names.allocate(['create', provider.name]);
    final arguments = <String>[];
    var index = 0;
    for (final dependency in provider.dependencies) {
      final value =
          dependency.isInjected ? _argument(dependency, index++) : 'null';
      final element = dependency.element;
      arguments.add(element.isNamed ? '${element.name}: $value' : value);
    }
    final call = CallEmitter.emit(type, arguments, indent: 6, reserved: 1);
    _members.add(
      '  static $type $name(List<Object?> arguments) =>\n      $call;\n',
    );
    return name;
  }

  String _argument(ScannedDependency dependency, int index) {
    final value = 'arguments[$index]';
    final type = _type(dependency);
    final acceptsAnything = const {'dynamic', 'void', 'Object?'}.contains(type);
    return acceptsAnything ? value : '$value as $type';
  }

  String _type(ScannedDependency dependency) {
    final type = dependency.element.type;
    final isMarked =
        dependency.isNullable && type is! DynamicType && type is! VoidType;
    return '${_types.nonNullable(type)}${isMarked ? '?' : ''}';
  }
}
