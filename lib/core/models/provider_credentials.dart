import 'package:flutter/foundation.dart';

/// Credentials required to authenticate a read-only mailbox session.
///
/// Secrets must only be stored in OS-backed secure storage and never logged.
@immutable
final class ProviderCredentials {
  /// Creates [ProviderCredentials] for a mailbox connection.
  const ProviderCredentials({
    required this.email,
    required this.secret,
    this.host,
    this.port = 993,
  });

  /// Mailbox account address.
  final String email;

  /// App password or access secret stored in Keychain / Keystore.
  final String secret;

  /// Optional custom server host for manual IMAP setups.
  final String? host;

  /// Server port (defaults to 993 for IMAPS).
  final int port;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ProviderCredentials &&
        other.email == email &&
        other.secret == secret &&
        other.host == host &&
        other.port == port;
  }

  @override
  int get hashCode => Object.hash(email, secret, host, port);

  /// Always redacts credentials to uphold zero-logging privacy guarantees.
  @override
  String toString() => 'ProviderCredentials(***)';
}
