import 'package:flutter/foundation.dart';

/// Describes the supported protocol capabilities of an email provider.
@immutable
final class ProviderCapabilities {
  /// Creates an immutable [ProviderCapabilities] descriptor.
  const ProviderCapabilities({
    required this.supportsReadOnlyExamine,
    required this.supportsUidValidity,
    required this.supportsBodyPeekFallback,
    required this.requiresAppPassword,
    this.defaultHost,
    this.defaultPort = 993,
    this.usesTls = true,
    this.defaultFolders = const <String>['INBOX'],
  });

  /// Whether the provider opens folders in strict read-only mode (`EXAMINE`).
  final bool supportsReadOnlyExamine;

  /// Whether incremental sync via `UIDVALIDITY` and UIDs is supported.
  final bool supportsUidValidity;

  /// Whether explicit on-request body peek fallback is supported.
  final bool supportsBodyPeekFallback;

  /// Whether onboarding must guide the user through creating an app password.
  final bool requiresAppPassword;

  /// Default server hostname (e.g., `imap.gmail.com`), if preset-based.
  final String? defaultHost;

  /// Default TLS port (993 for IMAPS).
  final int defaultPort;

  /// Whether TLS/SSL is enforced on connection.
  final bool usesTls;

  /// Default mailbox folders examined during sync.
  final List<String> defaultFolders;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ProviderCapabilities &&
        other.supportsReadOnlyExamine == supportsReadOnlyExamine &&
        other.supportsUidValidity == supportsUidValidity &&
        other.supportsBodyPeekFallback == supportsBodyPeekFallback &&
        other.requiresAppPassword == requiresAppPassword &&
        other.defaultHost == defaultHost &&
        other.defaultPort == defaultPort &&
        other.usesTls == usesTls &&
        listEquals(other.defaultFolders, defaultFolders);
  }

  @override
  int get hashCode => Object.hash(
        supportsReadOnlyExamine,
        supportsUidValidity,
        supportsBodyPeekFallback,
        requiresAppPassword,
        defaultHost,
        defaultPort,
        usesTls,
        Object.hashAll(defaultFolders),
      );
}
