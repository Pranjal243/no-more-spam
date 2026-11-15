import '../../core/errors/app_exception.dart';

/// Cooperative cancellation token for long-running IMAP header syncs.
final class CancellationToken {
  /// Creates an active [CancellationToken].
  CancellationToken();

  bool _isCancelled = false;

  /// Whether [cancel] has been requested.
  bool get isCancelled => _isCancelled;

  /// Marks this token as cancelled.
  void cancel() {
    _isCancelled = true;
  }

  /// Throws [ImapCancelledException] if cancellation was requested.
  void throwIfCancelled() {
    if (_isCancelled) {
      throw const ImapCancelledException();
    }
  }
}
