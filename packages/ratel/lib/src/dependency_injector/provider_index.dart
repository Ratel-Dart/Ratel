import '../runtime/instance_provider.dart';
import '../runtime/ratel_manifest.dart';
import 'injected_type.dart';

final class ProviderIndex {
  const ProviderIndex.empty() : _providers = const {};

  ProviderIndex._(RatelManifest manifest)
      : _providers = {
          for (final provider in manifest.instanceProviders)
            provider.type: provider,
        };

  factory ProviderIndex.of(RatelManifest manifest) =>
      _known[manifest] ??= ProviderIndex._(manifest);

  static final Expando<ProviderIndex> _known = Expando();

  final Map<InjectedType<Object?>, InstanceProvider<Object>> _providers;

  InstanceProvider<Object>? operator [](InjectedType<Object?> type) =>
      _providers[type];
}
