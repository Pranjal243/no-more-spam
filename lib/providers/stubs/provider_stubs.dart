import '../../core/models/provider_capabilities.dart';
import '../../core/models/provider_credentials.dart';
import '../email_provider.dart';
import '../provider_preset.dart';

/// Base class for Step 1 provider stubs whose runtime operations are deferred.
///
/// ## How to Add a New Provider
/// 1. Create a class implementing [EmailProvider] in `lib/providers/`.
/// 2. Define a unique lowercase [id], [displayName], and accurate
///    [capabilities].
/// 3. Implement [connect], [disconnect], and [listMessageHeaders] using
///    strictly read-only access (`EXAMINE` and `BODY.PEEK` for IMAP) and emit
///    provider-agnostic `MessageHeader` objects.
/// 4. Register the new provider inside `ProviderRegistry.withDefaults()` (or at
///    runtime via `ProviderRegistry.register`). Analysis and UI layers consume
///    [EmailProvider] and `MessageHeader` only and require no edits.
abstract base class UnimplementedEmailProviderStub implements EmailProvider {
  /// Creates a stub with fixed metadata.
  const UnimplementedEmailProviderStub();

  @override
  Future<void> connect(ProviderCredentials credentials) {
    throw UnimplementedError('not implemented: $id.connect');
  }

  @override
  Future<void> disconnect() {
    throw UnimplementedError('not implemented: $id.disconnect');
  }

  @override
  Future<HeaderSyncResult> listMessageHeaders({
    String folder = 'INBOX',
    int? sinceUid,
    DateTime? sinceDate,
    int? limit,
    void Function(HeaderSyncProgress progress)? onProgress,
  }) {
    throw UnimplementedError('not implemented: $id.listMessageHeaders');
  }
}

/// Step 1 stub for Gmail IMAP (`imap.gmail.com:993`, SSL/TLS, app password).
final class GmailImapProviderStub extends UnimplementedEmailProviderStub {
  /// Creates a [GmailImapProviderStub].
  const GmailImapProviderStub();

  @override
  String get id => ProviderPreset.gmail.providerId;

  @override
  String get displayName => ProviderPreset.gmail.displayName;

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities(
        supportsReadOnlyExamine: true,
        supportsUidValidity: true,
        supportsBodyPeekFallback: true,
        requiresAppPassword: true,
        defaultHost: ProviderPreset.gmail.host,
        defaultPort: ProviderPreset.gmail.port,
      );
}

/// Step 1 stub for Yahoo Mail IMAP (`imap.mail.yahoo.com:993`).
final class YahooImapProviderStub extends UnimplementedEmailProviderStub {
  /// Creates a [YahooImapProviderStub].
  const YahooImapProviderStub();

  @override
  String get id => ProviderPreset.yahoo.providerId;

  @override
  String get displayName => ProviderPreset.yahoo.displayName;

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities(
        supportsReadOnlyExamine: true,
        supportsUidValidity: true,
        supportsBodyPeekFallback: true,
        requiresAppPassword: true,
        defaultHost: ProviderPreset.yahoo.host,
        defaultPort: ProviderPreset.yahoo.port,
      );
}

/// Step 1 stub for iCloud Mail IMAP (`imap.mail.me.com:993`).
final class IcloudImapProviderStub extends UnimplementedEmailProviderStub {
  /// Creates an [IcloudImapProviderStub].
  const IcloudImapProviderStub();

  @override
  String get id => ProviderPreset.icloud.providerId;

  @override
  String get displayName => ProviderPreset.icloud.displayName;

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities(
        supportsReadOnlyExamine: true,
        supportsUidValidity: true,
        supportsBodyPeekFallback: true,
        requiresAppPassword: true,
        defaultHost: ProviderPreset.icloud.host,
        defaultPort: ProviderPreset.icloud.port,
      );
}

/// Placeholder stub for future Outlook / Microsoft 365 support.
final class OutlookProviderStub extends UnimplementedEmailProviderStub {
  /// Creates an [OutlookProviderStub].
  const OutlookProviderStub();

  @override
  String get id => 'outlook_future';

  @override
  String get displayName => 'Outlook';

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
        supportsReadOnlyExamine: true,
        supportsUidValidity: true,
        supportsBodyPeekFallback: true,
        requiresAppPassword: false,
        defaultHost: 'outlook.office365.com',
      );
}

/// Placeholder stub for future generic/self-hosted IMAP server support.
final class CustomImapProviderStub extends UnimplementedEmailProviderStub {
  /// Creates a [CustomImapProviderStub].
  const CustomImapProviderStub();

  @override
  String get id => 'custom_imap_future';

  @override
  String get displayName => 'Custom IMAP';

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
        supportsReadOnlyExamine: true,
        supportsUidValidity: true,
        supportsBodyPeekFallback: true,
        requiresAppPassword: true,
      );
}

/// Placeholder stub for future JMAP providers (e.g., Fastmail).
final class JmapProviderStub extends UnimplementedEmailProviderStub {
  /// Creates a [JmapProviderStub].
  const JmapProviderStub();

  @override
  String get id => 'jmap_future';

  @override
  String get displayName => 'Fastmail (JMAP)';

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
        supportsReadOnlyExamine: true,
        supportsUidValidity: false,
        supportsBodyPeekFallback: true,
        requiresAppPassword: true,
        defaultPort: 443,
      );
}
