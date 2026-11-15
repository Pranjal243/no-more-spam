import 'package:flutter/foundation.dart';

import '../provider_preset.dart';

/// Connection configuration for a read-only IMAP session.
///
/// Whitespace in [appPassword] is stripped automatically while preserving
/// dashes (for example `abcd-efgh-ijkl-mnop`).
@immutable
final class ImapConfig {
  /// Creates an [ImapConfig], normalizing [appPassword].
  ImapConfig({
    required this.host,
    required this.email,
    required String appPassword,
    this.port = 993,
    this.useSsl = true,
    this.providerId = 'custom_imap',
  }) : appPassword = normalizeAppPassword(appPassword);

  /// Gmail IMAP preset (`imap.gmail.com:993`, SSL/TLS).
  factory ImapConfig.gmail({
    required String email,
    required String appPassword,
  }) {
    return ImapConfig(
      host: ProviderPreset.gmail.host,
      email: email,
      appPassword: appPassword,
      providerId: ProviderPreset.gmail.providerId,
    );
  }

  /// Yahoo Mail IMAP preset (`imap.mail.yahoo.com:993`, SSL/TLS).
  factory ImapConfig.yahoo({
    required String email,
    required String appPassword,
  }) {
    return ImapConfig(
      host: ProviderPreset.yahoo.host,
      email: email,
      appPassword: appPassword,
      providerId: ProviderPreset.yahoo.providerId,
    );
  }

  /// iCloud Mail IMAP preset (`imap.mail.me.com:993`, SSL/TLS).
  factory ImapConfig.icloud({
    required String email,
    required String appPassword,
  }) {
    return ImapConfig(
      host: ProviderPreset.icloud.host,
      email: email,
      appPassword: appPassword,
      providerId: ProviderPreset.icloud.providerId,
    );
  }

  /// IMAP server hostname.
  final String host;

  /// IMAP port (defaults to 993 for IMAPS).
  final int port;

  /// Whether TLS/SSL is enabled (defaults to `true`).
  final bool useSsl;

  /// User mailbox address.
  final String email;

  /// Normalized app password with whitespace stripped and dashes kept.
  final String appPassword;

  /// Stable provider identifier (`gmail_imap`, `yahoo_imap`, `icloud_imap`,
  /// or `custom_imap`).
  final String providerId;

  /// Strips all whitespace characters while keeping dashes intact.
  static String normalizeAppPassword(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), '');

  /// Whether this configuration targets Apple iCloud IMAP.
  bool get isIcloud =>
      providerId == ProviderPreset.icloud.providerId ||
      host.toLowerCase() == ProviderPreset.icloud.host;

  /// Ordered login usernames to try.
  ///
  /// For iCloud, tries the local part without the domain first, then falls back
  /// to the full email address.
  List<String> get loginCandidates {
    final trimmed = email.trim();
    if (!isIcloud) {
      return <String>[trimmed];
    }
    final atIndex = trimmed.indexOf('@');
    if (atIndex <= 0) {
      return <String>[trimmed];
    }
    final localPart = trimmed.substring(0, atIndex);
    return <String>[localPart, trimmed];
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ImapConfig &&
        other.host == host &&
        other.port == port &&
        other.useSsl == useSsl &&
        other.email == email &&
        other.appPassword == appPassword &&
        other.providerId == providerId;
  }

  @override
  int get hashCode =>
      Object.hash(host, port, useSsl, email, appPassword, providerId);

  /// Redacts email and app password to prevent credential leaks in logs.
  @override
  String toString() =>
      'ImapConfig(providerId: $providerId, host: $host, port: $port, '
      'useSsl: $useSsl)';
}
