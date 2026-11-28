import 'package:flutter/foundation.dart';

import '../data/app_local_data_store.dart';
import '../data/local_sync_state_store.dart';
import '../data/sync_state_repository.dart';

/// Where scan results are kept.
enum StorageProtectionMode {
  /// Saved in the app's data directory, which is excluded from backups (and
  /// on iOS encrypted with a device passcode).
  savedProtected,

  /// Kept in memory for this session only, because device protection could
  /// not be confirmed. Nothing is written to disk.
  memoryOnly,
}

/// What the app holds on this device right now, read from the real stores.
///
/// Any value is `null` when its store could not be read.
@immutable
final class StoredDataReport {
  /// Creates a [StoredDataReport].
  const StoredDataReport({
    required this.credentialsStored,
    required this.sendersStored,
    required this.lastScanAt,
    required this.protectionMode,
  });

  /// Whether an email address and app password are in secure storage.
  final bool? credentialsStored;

  /// Number of senders in the local sender data.
  final int? sendersStored;

  /// Time of the last completed scan (from the sync checkpoint), if any.
  final DateTime? lastScanAt;

  /// How scan results are kept.
  final StorageProtectionMode? protectionMode;
}

/// Builds a [StoredDataReport] straight from the stores the app uses, so the
/// "What is stored on this device" panel can never drift from reality.
final class StoredDataInspector {
  /// Creates a [StoredDataInspector].
  const StoredDataInspector({
    required this.credentialStore,
    required this.aggregateStore,
    required this.syncStateRepository,
  });

  /// Secure credential storage.
  final CredentialStore credentialStore;

  /// Per-sender data.
  final SenderAggregateStore aggregateStore;

  /// Sync checkpoints.
  final SyncStateRepository syncStateRepository;

  /// Reads every store. Never throws.
  Future<StoredDataReport> inspect() async {
    final store = aggregateStore;
    return StoredDataReport(
      credentialsStored: await _orNull(credentialStore.hasAny),
      sendersStored:
          await _orNull(() async => (await aggregateStore.loadAll()).length),
      lastScanAt: await _orNull<DateTime?>(syncStateRepository.lastSyncedAt),
      protectionMode: store is LocalStorageMode
          ? await _orNull(
              () async => await (store as LocalStorageMode).isMemoryOnly()
                  ? StorageProtectionMode.memoryOnly
                  : StorageProtectionMode.savedProtected,
            )
          : null,
    );
  }

  static Future<T?> _orNull<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on Object {
      return null;
    }
  }
}
