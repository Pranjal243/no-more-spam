import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

import '../helpers/in_memory_local_data_store.dart';

final class _MemoryCredentialStore implements CredentialStore {
  @override
  Future<bool> hasAny() async => _values.isNotEmpty;

  final Map<String, ProviderCredentials> _values = {};

  @override
  Future<ProviderCredentials?> read(String providerId) async =>
      _values[providerId];

  @override
  Future<void> write(String providerId, ProviderCredentials credentials) async {
    _values[providerId] = credentials;
  }

  @override
  Future<void> delete(String providerId) async {
    _values.remove(providerId);
  }

  @override
  Future<void> clearAll() async => _values.clear();
}

SenderAggregate _aggregate() => SenderAggregate(
      senderAddress: 'news@digest.example',
      senderKey: 'domain:digest.example',
      senderDomain: 'digest.example',
      messageCount: 4,
      lastReceivedAt: DateTime.utc(2026, 10, 20),
      hasListUnsubscribe: true,
      hasOneClickUnsubscribe: false,
    );

SyncState _syncState() => SyncState(
      providerId: 'gmail',
      folder: 'INBOX',
      uidValidity: 7,
      lastSyncedUid: 120,
      lastSyncedAt: DateTime.utc(2026, 10, 20),
    );

void main() {
  group('AppLocalDataStore', () {
    // Plain test(): real file I/O is fine outside the widget-test zone.
    test('session wipe deletes the on-disk aggregates and sync state',
        () async {
      final dir = await Directory.systemTemp.createTemp('offlist_wipe_');
      addTearDown(() => dir.delete(recursive: true));
      final store = AppLocalDataStore(directoryProvider: () async => dir);
      await store.saveAll(<SenderAggregate>[_aggregate()]);
      await store.save(_syncState());
      final file = File('${dir.path}/inbox_reset_state.json');
      expect(await file.exists(), isTrue);

      final session = OnboardingSessionController(
        credentialStore: _MemoryCredentialStore(),
        progressStore: InMemoryWizardProgressStore(),
        aggregateStore: store,
        syncStateRepository: store,
      );
      addTearDown(session.dispose);
      await session.wipeAll();

      expect(await file.exists(), isFalse);
      expect(await store.loadAll(), isEmpty);
      expect(await store.load('gmail', 'INBOX'), isNull);
    });

    test('retries the directory lookup after a failure', () async {
      final dir = await Directory.systemTemp.createTemp('offlist_retry_');
      addTearDown(() => dir.delete(recursive: true));
      var calls = 0;
      final store = AppLocalDataStore(
        directoryProvider: () async {
          calls++;
          if (calls == 1) {
            throw const FileSystemException('not ready');
          }
          return dir;
        },
      );

      await expectLater(store.loadAll(), throwsA(isA<FileSystemException>()));
      await store.saveAll(<SenderAggregate>[_aggregate()]);
      expect(await store.loadAll(), hasLength(1));
      expect(calls, 2);
    });
  });

  group('resolveSharedLocalStores', () {
    test('with nothing injected, both roles share one app store', () {
      var created = 0;
      final stores = resolveSharedLocalStores(
        createDefault: () {
          created++;
          return AppLocalDataStore(
            directoryProvider: () async => Directory.systemTemp,
          );
        },
      );

      expect(created, 1);
      expect(stores.aggregateStore, isA<AppLocalDataStore>());
      // The session wipes through syncStateRepository/aggregateStore and the
      // Review controller persists through the same instance.
      expect(
        identical(stores.aggregateStore, stores.syncStateRepository),
        isTrue,
      );
    });

    test('a store injected for one role serves both', () {
      final store = InMemoryLocalDataStore();
      var created = 0;
      AppLocalDataStore create() {
        created++;
        return AppLocalDataStore();
      }

      final fromSync = resolveSharedLocalStores(
        syncStateRepository: store,
        createDefault: create,
      );
      final fromAgg = resolveSharedLocalStores(
        aggregateStore: store,
        createDefault: create,
      );

      expect(identical(fromSync.aggregateStore, store), isTrue);
      expect(identical(fromAgg.syncStateRepository, store), isTrue);
      expect(created, 0);
    });
  });
}
