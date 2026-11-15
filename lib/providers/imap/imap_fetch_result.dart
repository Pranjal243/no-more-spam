import 'package:flutter/foundation.dart';

import '../../core/models/email_message.dart';
import '../../core/models/sync_state.dart';

/// Output of `ImapReaderService.fetchNewHeaders`.
@immutable
final class ImapFetchResult {
  /// Creates an [ImapFetchResult].
  const ImapFetchResult({
    required this.messages,
    required this.syncState,
  });

  /// Newly fetched message headers in ascending UID order.
  final List<EmailMessage> messages;

  /// Updated [SyncState] produced only after all batches completed.
  final SyncState syncState;
}
