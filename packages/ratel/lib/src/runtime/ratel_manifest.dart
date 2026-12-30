import 'controller_definition.dart';
import 'instance_provider.dart';
import 'json_codec_definition.dart';
import 'provider_definition.dart';

final class RatelManifest {
  const RatelManifest({
    this.controllers = const [],
    this.jsonCodecs = const [],
    this.providers = const [],
    this.isolateSetup = const [],
  });

  final List<ControllerDefinition<Object>> controllers;
  final List<JsonCodecDefinition<Object>> jsonCodecs;
  final List<ProviderDefinition<Object>> providers;
  final List<void Function()> isolateSetup;

  Iterable<InstanceProvider<Object>> get instanceProviders => [
        for (final controller in controllers)
          if (controller.create != null) controller,
        ...providers,
      ];
}
