import '../core/errors/app_exception.dart';
import 'email_provider.dart';
import 'stubs/provider_stubs.dart';

/// Central registry for resolving [EmailProvider] implementations by ID.
///
/// New providers plug into the app solely by registering an [EmailProvider]
/// implementation here—without modifying analysis or UI code.
final class ProviderRegistry {
  /// Creates an empty [ProviderRegistry].
  ProviderRegistry();

  /// Creates a [ProviderRegistry] pre-populated with Step 1 provider stubs.
  factory ProviderRegistry.withDefaults() {
    final registry = ProviderRegistry();
    registry.register(const GmailImapProviderStub());
    registry.register(const YahooImapProviderStub());
    registry.register(const IcloudImapProviderStub());
    registry.register(const OutlookProviderStub());
    registry.register(const CustomImapProviderStub());
    registry.register(const JmapProviderStub());
    return registry;
  }

  final Map<String, EmailProvider> _providers = <String, EmailProvider>{};

  /// Registers [provider] under its [EmailProvider.id].
  ///
  /// Throws [ArgumentError] if a provider with the same ID is already
  /// registered unless [allowReplace] is `true`.
  void register(EmailProvider provider, {bool allowReplace = false}) {
    if (!allowReplace && _providers.containsKey(provider.id)) {
      throw ArgumentError.value(
        provider.id,
        'provider.id',
        'Provider is already registered.',
      );
    }
    _providers[provider.id] = provider;
  }

  /// Removes the provider registered under [providerId], if present.
  EmailProvider? unregister(String providerId) {
    return _providers.remove(providerId);
  }

  /// Returns `true` if a provider is registered for [providerId].
  bool contains(String providerId) => _providers.containsKey(providerId);

  /// Resolves the [EmailProvider] registered under [providerId].
  ///
  /// Throws [ProviderNotFoundException] when [providerId] is not registered.
  EmailProvider resolve(String providerId) {
    final provider = _providers[providerId];
    if (provider == null) {
      throw ProviderNotFoundException(providerId);
    }
    return provider;
  }

  /// Unmodifiable list of all registered [EmailProvider] instances.
  List<EmailProvider> get all =>
      List<EmailProvider>.unmodifiable(_providers.values);

  /// Unmodifiable list of registered provider IDs.
  List<String> get ids => List<String>.unmodifiable(_providers.keys);
}
