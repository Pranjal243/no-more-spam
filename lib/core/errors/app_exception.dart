/// Base exception for domain errors inside InboxReset.
sealed class AppException implements Exception {
  /// Creates an [AppException] with a non-sensitive diagnostic [message].
  const AppException(this.message);

  /// Safe, non-PII diagnostic description.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when resolving an unregistered provider ID from `ProviderRegistry`.
final class ProviderNotFoundException extends AppException {
  /// Creates a [ProviderNotFoundException] for [providerId].
  const ProviderNotFoundException(this.providerId)
      : super('No email provider registered for id "$providerId".');

  /// The unknown provider identifier that was requested.
  final String providerId;
}

/// Thrown when a provider cannot establish or maintain a mailbox connection.
final class ProviderConnectionException extends AppException {
  /// Creates a [ProviderConnectionException] with a safe [message].
  const ProviderConnectionException(super.message);
}

/// Thrown when IMAP authentication fails (`NO` / `[AUTHENTICATIONFAILED]`).
final class AuthFailed extends AppException {
  /// Creates an [AuthFailed] exception preserving [serverMessage].
  const AuthFailed({
    required this.serverMessage,
    String message = 'IMAP authentication failed.',
  }) : super(message);

  /// Raw error response returned by the IMAP server.
  final String serverMessage;

  @override
  String toString() => 'AuthFailed: $message ($serverMessage)';
}

/// Thrown on socket, DNS, or connection-drop network errors.
final class NetworkError extends AppException {
  /// Creates a [NetworkError] with a safe [message] and optional [cause].
  const NetworkError(
    super.message, {
    this.cause,
  });

  /// Underlying socket or I/O cause.
  final Object? cause;
}

/// Thrown when an IMAP connect or command exceeds its configured timeout.
final class TimeoutError extends AppException {
  /// Creates a [TimeoutError] for an operation that exceeded [duration].
  const TimeoutError(
    super.message, {
    required this.duration,
  });

  /// Configured timeout duration that elapsed.
  final Duration duration;
}

/// Thrown when TLS handshake or certificate verification fails.
final class TlsError extends AppException {
  /// Creates a [TlsError] with a safe [message] and optional [cause].
  const TlsError(
    super.message, {
    this.cause,
  });

  /// Underlying TLS or certificate exception.
  final Object? cause;
}

/// Thrown when the IMAP server rejects a command with `NO` or `BAD`.
final class ServerRejected extends AppException {
  /// Creates a [ServerRejected] preserving the server's [serverMessage].
  const ServerRejected({
    required this.serverMessage,
    String message = 'IMAP server rejected the command.',
  }) : super(message);

  /// Raw response message returned by the IMAP server.
  final String serverMessage;

  @override
  String toString() => 'ServerRejected: $message ($serverMessage)';
}

/// Thrown when an in-progress IMAP sync is cancelled by the caller.
final class ImapCancelledException extends AppException {
  /// Creates an [ImapCancelledException].
  const ImapCancelledException([super.message = 'IMAP operation cancelled.']);
}
