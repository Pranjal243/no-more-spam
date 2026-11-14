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
