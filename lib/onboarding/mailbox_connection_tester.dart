import '../core/models/provider_credentials.dart';
import '../data/secure_credential_store.dart';
import '../data/sync_state_repository.dart';
import '../providers/imap/imap_config.dart';
import '../providers/imap/imap_reader_service.dart';
import 'provider_guides.dart';

/// Tests a read-only IMAP connection and writes credentials to secure storage.
abstract interface class MailboxConnectionTester {
  /// Verifies read-only IMAP access for [guide] using [email] and
  /// [appPassword], and stores credentials securely only after success.
  Future<void> testAndSave({
    required ProviderGuide guide,
    required String email,
    required String appPassword,
  });
}

/// Default [MailboxConnectionTester] wired to [ImapReaderService] and
/// [CredentialStore].
final class ImapMailboxConnectionTester implements MailboxConnectionTester {
  /// Creates an [ImapMailboxConnectionTester].
  ImapMailboxConnectionTester({
    CredentialStore? credentialStore,
    ImapClientFactory? clientFactory,
  })  : _credentialStore = credentialStore ?? SecureCredentialStore(),
        _clientFactory = clientFactory;

  final CredentialStore _credentialStore;
  final ImapClientFactory? _clientFactory;

  @override
  Future<void> testAndSave({
    required ProviderGuide guide,
    required String email,
    required String appPassword,
  }) async {
    final trimmedEmail = email.trim();
    final normalizedPassword = ImapConfig.normalizeAppPassword(appPassword);
    final config = ImapConfig(
      host: guide.imapPreset.host,
      port: guide.imapPreset.port,
      useSsl: guide.imapPreset.useSsl,
      email: trimmedEmail,
      appPassword: normalizedPassword,
      providerId: guide.id,
    );
    final service = ImapReaderService(
      config: config,
      credentialStore: _credentialStore,
      clientFactory: _clientFactory,
    );
    await service.testConnection(configOverride: config);
    await _credentialStore.write(
      guide.id,
      ProviderCredentials(
        email: trimmedEmail,
        secret: config.appPassword,
        host: config.host,
        port: config.port,
      ),
    );
  }
}
