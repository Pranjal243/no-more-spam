import 'package:flutter/foundation.dart';

import '../core/models/message_header.dart';
import '../core/models/provider_capabilities.dart';
import '../core/models/provider_credentials.dart';

/// Progress snapshot emitted during incremental header synchronization.
@immutable
final class HeaderSyncProgress {
  /// Creates a [HeaderSyncProgress] update.
  const HeaderSyncProgress({
    required this.folder,
    required this.fetchedCount,
    this.totalEstimated,
  });

  /// Folder currently being examined.
  final String folder;

  /// Number of headers fetched so far in this batch.
  final int fetchedCount;

  /// Estimated total messages matching the query, if known.
  final int? totalEstimated;
}

/// Result returned by [EmailProvider.listMessageHeaders].
@immutable
final class HeaderSyncResult {
  /// Creates a [HeaderSyncResult].
  const HeaderSyncResult({
    required this.headers,
    required this.uidValidity,
    required this.lastUid,
    this.hasMore = false,
  });

  /// Provider-agnostic message headers fetched in read-only mode.
  final List<MessageHeader> headers;

  /// Folder `UIDVALIDITY` token for incremental sync checkpoints.
  final int uidValidity;

  /// Highest UID observed in this batch.
  final int lastUid;

  /// Whether more headers remain beyond the requested [limit].
  final bool hasMore;
}

/// Contract that every mailbox provider must implement.
///
/// Implementations must strictly uphold InboxReset's privacy guarantees:
/// - Open folders strictly read-only (`EXAMINE`, never `SELECT`).
/// - Fetch headers only (`BODY.PEEK`), never altering `\Seen` flags.
/// - Never send credentials, headers, or addresses to external backends.
abstract interface class EmailProvider {
  /// Stable, lowercase identifier (e.g., `gmail_imap`, `yahoo_imap`).
  String get id;

  /// Human-readable name displayed in onboarding and account selectors.
  String get displayName;

  /// Protocol capabilities and connection defaults for this provider.
  ProviderCapabilities get capabilities;

  /// Authenticates and opens a read-only session using [credentials].
  Future<void> connect(ProviderCredentials credentials);

  /// Gracefully closes the active mailbox session and clears transient state.
  Future<void> disconnect();

  /// Fetches provider-agnostic [MessageHeader] records in read-only mode.
  ///
  /// When [sinceUid] is supplied, implementations should resume incrementally
  /// from `sinceUid + 1` as long as `UIDVALIDITY` matches.
  Future<HeaderSyncResult> listMessageHeaders({
    String folder = 'INBOX',
    int? sinceUid,
    DateTime? sinceDate,
    int? limit,
    void Function(HeaderSyncProgress progress)? onProgress,
  });
}
