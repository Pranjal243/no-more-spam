import 'package:flutter/foundation.dart';

/// Persisted incremental sync checkpoint for a single account and mailbox.
///
/// Stores only protocol sync pointers (`uidValidity` and `lastSyncedUid`),
/// never message subjects, bodies, or credentials.
@immutable
final class SyncState {
  /// Creates an immutable [SyncState].
  const SyncState({
    required this.providerId,
    required this.folder,
    required this.uidValidity,
    required this.lastSyncedUid,
    required this.lastSyncedAt,
    this.accountId = '',
  });

  /// Creates an initial empty [SyncState] for first-time syncs.
  factory SyncState.initial({
    required String providerId,
    String folder = 'INBOX',
    String accountId = '',
  }) {
    return SyncState(
      providerId: providerId,
      folder: folder,
      uidValidity: 0,
      lastSyncedUid: 0,
      lastSyncedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      accountId: accountId,
    );
  }

  /// Identifier of the `EmailProvider` this state belongs to.
  final String providerId;

  /// Optional non-sensitive account scope key (e.g. hashed address or alias).
  final String accountId;

  /// Mailbox folder name (e.g., `INBOX`).
  final String folder;

  /// IMAP `UIDVALIDITY` token; if it changes, a full resync is required.
  final int uidValidity;

  /// Highest message UID processed in the previous sync.
  final int lastSyncedUid;

  /// Timestamp of the last completed sync.
  final DateTime lastSyncedAt;

  /// Returns an updated copy of this [SyncState].
  SyncState copyWith({
    String? providerId,
    String? accountId,
    String? folder,
    int? uidValidity,
    int? lastSyncedUid,
    DateTime? lastSyncedAt,
  }) {
    return SyncState(
      providerId: providerId ?? this.providerId,
      accountId: accountId ?? this.accountId,
      folder: folder ?? this.folder,
      uidValidity: uidValidity ?? this.uidValidity,
      lastSyncedUid: lastSyncedUid ?? this.lastSyncedUid,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SyncState &&
        other.providerId == providerId &&
        other.accountId == accountId &&
        other.folder == folder &&
        other.uidValidity == uidValidity &&
        other.lastSyncedUid == lastSyncedUid &&
        other.lastSyncedAt == lastSyncedAt;
  }

  @override
  int get hashCode => Object.hash(
        providerId,
        accountId,
        folder,
        uidValidity,
        lastSyncedUid,
        lastSyncedAt,
      );
}

/// Most recent [SyncState.lastSyncedAt] in [states], ignoring never-synced
/// placeholders (epoch), or `null`.
DateTime? latestSyncedAt(Iterable<SyncState> states) {
  DateTime? latest;
  for (final state in states) {
    final at = state.lastSyncedAt;
    if (at.millisecondsSinceEpoch == 0) {
      continue;
    }
    if (latest == null || at.isAfter(latest)) {
      latest = at;
    }
  }
  return latest;
}
