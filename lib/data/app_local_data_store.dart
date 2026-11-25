import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/models/sync_state.dart';
import 'local_file_protection.dart';
import 'local_sync_state_store.dart';
import 'sync_state_repository.dart';

/// The app's single on-device store for sync checkpoints and per-sender
/// aggregates, located in the platform's app-support directory.
///
/// The directory is resolved lazily on first use, so the store can be
/// created synchronously at start-up and shared by every component that reads
/// or wipes local data (onboarding session, Review controller). Sharing one
/// instance is what lets "Wipe local data" actually remove the aggregates.
final class AppLocalDataStore
    implements SenderAggregateStore, SyncStateRepository {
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
  Future<FileLocalDataStore>? _store;

  Future<FileLocalDataStore> _resolve() {
    final existing = _store;
    if (existing != null) {
      return existing;
    }
    final resolving = _open();
    _store = resolving;
    // Do not cache a failed lookup; the next call retries.
    resolving.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_store, resolving)) {
          _store = null;
        }
      },
    );
    return resolving;
  }

  /// First use: protect the directory (iOS: no backups, encrypted at rest),
  /// then drop full unsubscribe targets left by older builds, before any
  /// data is read or written.
  Future<FileLocalDataStore> _open() async {
    final directory = await _directoryProvider();
    await _protection.protect(directory);
    final store = FileLocalDataStore(directory);
    await store.scrubLegacyUnsubscribeTargets();
    return store;
  }

  @override
  Future<List<SenderAggregate>> loadAll() async => (await _resolve()).loadAll();

  @override
  Future<void> saveAll(List<SenderAggregate> aggregates) async =>
      (await _resolve()).saveAll(aggregates);

  @override
  Future<SyncState?> load(String providerId, String folder) async =>
      (await _resolve()).load(providerId, folder);

  @override
  Future<void> save(SyncState state) async => (await _resolve()).save(state);

  @override
  Future<void> clearAll() async => (await _resolve()).clearAll();
}
