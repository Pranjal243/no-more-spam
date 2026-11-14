import 'package:flutter/foundation.dart';

/// Built-in IMAP server presets for primary supported providers.
@immutable
final class ProviderPreset {
  /// Creates an immutable [ProviderPreset].
  const ProviderPreset({
    required this.providerId,
    required this.displayName,
    required this.host,
    this.port = 993,
    this.usesTls = true,
  });

  /// Gmail IMAP preset (`imap.gmail.com:993`, SSL/TLS, app password).
  static const ProviderPreset gmail = ProviderPreset(
    providerId: 'gmail_imap',
    displayName: 'Gmail',
    host: 'imap.gmail.com',
  );

  /// Yahoo Mail IMAP preset (`imap.mail.yahoo.com:993`, SSL/TLS, app password).
  static const ProviderPreset yahoo = ProviderPreset(
    providerId: 'yahoo_imap',
    displayName: 'Yahoo Mail',
    host: 'imap.mail.yahoo.com',
  );

  /// iCloud Mail IMAP preset (`imap.mail.me.com:993`, SSL/TLS, app password).
  static const ProviderPreset icloud = ProviderPreset(
    providerId: 'icloud_imap',
    displayName: 'iCloud Mail',
    host: 'imap.mail.me.com',
  );

  /// All built-in Step 1 presets in recommended display order.
  static const List<ProviderPreset> builtIn = <ProviderPreset>[
    gmail,
    yahoo,
    icloud,
  ];

  /// Matching `EmailProvider.id`.
  final String providerId;

  /// Localized-friendly fallback display label.
  final String displayName;

  /// Default IMAPS server hostname.
  final String host;

  /// Default IMAPS port.
  final int port;

  /// Whether TLS/SSL is required.
  final bool usesTls;
}
