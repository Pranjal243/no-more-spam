import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/models/sync_state.dart';
import 'local_file_protection.dart';
import 'local_sync_state_store.dart';
import 'sync_state_repository.dart';

/// Reports whether a store keeps data for the session only.
abstract interface class LocalStorageMode {
  /// `true` when nothing is written to disk (results last for the session).
  Future<bool> isMemoryOnly();
}

/// Session-only store: keeps sync checkpoints and aggregates in memory and
/// writes nothing to disk.
final class MemoryOnlyLocalDataStore
    implements SenderAggregateStore, SyncStateRepository, LocalStorageMode {
  List<SenderAggregate> _aggregates = const <SenderAggregate>[];
  final Map<String, SyncState> _syncStates = <String, SyncState>{};

  @override
  Future<bool> isMemoryOnly() async => true;

  @override
  Future<List<SenderAggregate>> loadAll() async => _aggregates;

  @override
  Future<void> saveAll(List<SenderAggregate> aggregates) async {
    _aggregates = List<SenderAggregate>.unmodifiable(aggregates);
  }

  @override
  Future<SyncState?> load(String providerId, String folder) async =>
      _syncStates['$providerId::$folder'];

  @override
  Future<void> save(SyncState state) async {
    _syncStates['${state.providerId}::${state.folder}'] = state;
  }

  @override
  Future<void> clearAll() async {
    _aggregates = const <SenderAggregate>[];
    _syncStates.clear();
  }

  @override
  Future<DateTime?> lastSyncedAt() async => latestSyncedAt(_syncStates.values);
}

/// The app's single on-device store for sync checkpoints and per-sender
/// aggregates, located in the platform's app-support directory.
///
/// The directory is resolved lazily on first use, so the store can be
/// created synchronously at start-up and shared by every component that reads
/// or wipes local data (onboarding session, Review controller). Sharing one
/// instance is what lets "Wipe local data" actually remove the aggregates.
///
/// Sender data is written to disk only when [LocalFileProtection] confirms
/// the directory is protected (iOS: excluded from backups, encrypted at rest,
/// device passcode set). Otherwise the store runs in memory-only mode for the
/// session and never writes the file unprotected.
final class AppLocalDataStore
    implements SenderAggregateStore, SyncStateRepository, LocalStorageMode {
  /// Creates an [AppLocalDataStore]. [directoryProvider] defaults to
  /// `getApplicationSupportDirectory`; [protection] defaults to
  /// [PlatformLocalFileProtection]. Both are injectable for tests.
  AppLocalDataStore({
    Future<Directory> Function()? directoryProvider,
    LocalFileProtection? protection,
  })  : _directoryProvider =
            directoryProvider ?? getApplicationSupportDirectory,
        _protection = protection ?? const PlatformLocalFileProtection();

  final Future<Directory> Function() _directoryProvider;
  final LocalFileProtection _protection;
  Future<_Backing>? _backing;

  Future<_Backing> _resolve() {
    final existing = _backing;
    if (existing != null) {
      return existing;
    }
    final resolving = _open();
    _backing = resolving;
    // Do not cache a failed lookup; the next call retries.
    resolving.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_backing, resolving)) {
          _backing = null;
        }
      },
    );
    return resolving;
  }

  /// First use: protect the directory, then (only if protected) drop data
  /// left by older builds, before anything is read or written.
  Future<_Backing> _open() async {
    final directory = await _directoryProvider();
    final status = await _protection.protect(directory);
    final file = FileLocalDataStore(directory);
    if (!status.isProtected) {
      final memory = MemoryOnlyLocalDataStore();
      return _Backing(
        aggregates: memory,
        sync: memory,
        file: file,
        memoryOnly: true,
      );
    }
    await file.scrubLegacyUnsubscribeTargets();
    return _Backing(
      aggregates: file,
      sync: file,
      file: file,
      memoryOnly: false,
    );
  }

  @override
  Future<bool> isMemoryOnly() async => (await _resolve()).memoryOnly;

  @override
  Future<List<SenderAggregate>> loadAll() async =>
      (await _resolve()).aggregates.loadAll();

  @override
  Future<void> saveAll(List<SenderAggregate> aggregates) async =>
      (await _resolve()).aggregates.saveAll(aggregates);

  @override
  Future<SyncState?> load(String providerId, String folder) async =>
      (await _resolve()).sync.load(providerId, folder);

  @override
  Future<void> save(SyncState state) async =>
      (await _resolve()).sync.save(state);

  @override
  Future<DateTime?> lastSyncedAt() async =>
      (await _resolve()).sync.lastSyncedAt();

  @override
  Future<void> clearAll() async {
    final backing = await _resolve();
    await backing.aggregates.clearAll();
    // Deleting is always safe: also remove a file an earlier, protected
    // session may have written.
    await backing.file.clearAll();
  }
}

final class _Backing {
  _Backing({
    required this.aggregates,
    required this.sync,
    required this.file,
    required this.memoryOnly,
  });

  final SenderAggregateStore aggregates;
  final SyncStateRepository sync;
  final FileLocalDataStore file;
  final bool memoryOnly;
}
