import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

import '../helpers/in_memory_local_data_store.dart';
import '../helpers/memory_credentials.dart';

SenderAggregate _sender(
  String domain, {
  UnsubscribeStatus status = UnsubscribeStatus.none,
  DateTime? guideOpenedAt,
}) =>
    SenderAggregate(
      senderAddress: 'news@$domain',
      senderKey: 'domain:$domain',
      senderDomain: domain,
      messageCount: 3,
      lastReceivedAt: DateTime.utc(2026, 11, 20),
      hasListUnsubscribe: true,
      hasOneClickUnsubscribe: false,
      unsubscribe: status == UnsubscribeStatus.none
          ? UnsubscribeRecord.none
          : UnsubscribeRecord(
              status: status,
              requestedAt: DateTime.utc(2026, 11, 10),
            ),
      deletionGuideOpenedAt: guideOpenedAt,
    );

MessageHeader _mail(int uid, DateTime date) => MessageHeader(
      uid: uid,
      fromAddress: 'Weekly <news@digest.example>',
      subject: 'Private subject line',
      date: date,
      listId: '<weekly.digest.example>',
    );

const _engine = InboxAnalysisEngine(useIsolate: false);

void main() {
  group('FinishSummary', () {
    test('counts statuses and opened guides from aggregates only', () {
      final summary = FinishSummary.fromAggregates(<SenderAggregate>[
        _sender('a.example', status: UnsubscribeStatus.requested),
        _sender('b.example', status: UnsubscribeStatus.openedLink),
        _sender('c.example', status: UnsubscribeStatus.stillReceiving),
        _sender('d.example', status: UnsubscribeStatus.needsAttention),
        _sender('e.example', status: UnsubscribeStatus.pending),
        _sender('f.example', guideOpenedAt: DateTime.utc(2026, 11, 2)),
        _sender(
          'g.example',
          status: UnsubscribeStatus.requested,
          guideOpenedAt: DateTime.utc(2026, 11, 3),
        ),
        _sender('h.example'),
      ]);
      expect(summary.unsubscribed, 3);
      expect(summary.stillReceiving, 1);
      expect(summary.guidesOpened, 2);
    });

    test('is all zeros with no data', () {
      final summary = FinishSummary.fromAggregates(const <SenderAggregate>[]);
      expect(
        <int>[
          summary.unsubscribed,
          summary.stillReceiving,
          summary.guidesOpened,
        ],
        <int>[0, 0, 0],
      );
    });
  });

  group('deletionGuideOpenedAt', () {
    test('round-trips through JSON as a time only', () {
      final aggregate =
          _sender('a.example', guideOpenedAt: DateTime.utc(2026, 11, 2, 8));
      final json = jsonEncode(aggregate.toJson());
      expect(json, contains('"deletionGuideOpenedAt":"2026-11-02T08:00:00'));
      expect(
        SenderAggregate.fromJson(jsonDecode(json) as Map<String, dynamic>),
        aggregate,
      );
      expect(
        jsonEncode(_sender('b.example').toJson()),
        isNot(contains('deletionGuideOpenedAt')),
      );
    });

    test('survives full and incremental scans, and no subject is stored',
        () async {
      final store = InMemoryLocalDataStore();
      final first = await _engine.analyzeAndPersist(
        <MessageHeader>[_mail(1, DateTime.utc(2026, 11))],
        aggregateStore: store,
      );
      final key = first.senders.single.senderKey;
      final opened = InboxAnalysisEngine.withDeletionGuideOpened(first, {
        key: DateTime.utc(2026, 11, 5),
      });
      await store.saveAll(opened.aggregates);

      await _engine.analyzeAndPersist(
        <MessageHeader>[_mail(2, DateTime.utc(2026, 11, 6))],
        aggregateStore: store,
        mergeWithExisting: true,
      );
      expect(
        (await store.loadAll()).single.deletionGuideOpenedAt,
        DateTime.utc(2026, 11, 5),
      );

      await _engine.analyzeAndPersist(
        <MessageHeader>[_mail(3, DateTime.utc(2026, 11, 7))],
        aggregateStore: store,
      );
      expect(
        (await store.loadAll()).single.deletionGuideOpenedAt,
        DateTime.utc(2026, 11, 5),
      );
      expect(store.persistedJson, isNot(contains('Private subject line')));
    });
  });

  group('StoredDataInspector', () {
    test('reports the real contents of the stores', () async {
      final keychain = MemorySecureStorageBackend();
      final credentials = SecureCredentialStore(backend: keychain);
      final data = InMemoryLocalDataStore();
      final inspector = StoredDataInspector(
        credentialStore: credentials,
        aggregateStore: data,
        syncStateRepository: data,
      );

      var report = await inspector.inspect();
      expect(report.credentialsStored, isFalse);
      expect(report.sendersStored, 0);
      expect(report.lastScanAt, isNull);
      expect(report.protectionMode, isNull, reason: 'store has no mode');

      await credentials.write('gmail_imap', fakeCredentials);
      await data.saveAll(<SenderAggregate>[
        _sender('a.example'),
        _sender('b.example'),
      ]);
      await data.save(
        SyncState(
          providerId: 'gmail_imap',
          folder: 'INBOX',
          uidValidity: 1,
          lastSyncedUid: 9,
          lastSyncedAt: DateTime.utc(2026, 11, 27, 18),
        ),
      );

      report = await inspector.inspect();
      expect(report.credentialsStored, isTrue);
      expect(report.sendersStored, 2);
      expect(report.lastScanAt, DateTime.utc(2026, 11, 27, 18));
    });

    test('credential check ignores other secure-storage entries', () async {
      final keychain = MemorySecureStorageBackend()
        ..values['some.other.key'] = 'x';
      expect(
        await SecureCredentialStore(backend: keychain).hasAny(),
        isFalse,
      );
    });

    test('reports memory-only mode', () async {
      final memory = MemoryOnlyLocalDataStore();
      final report = await StoredDataInspector(
        credentialStore: SecureCredentialStore(
          backend: MemorySecureStorageBackend(),
        ),
        aggregateStore: memory,
        syncStateRepository: memory,
      ).inspect();
      expect(report.protectionMode, StorageProtectionMode.memoryOnly);
    });

    test('unreadable stores are reported as unknown, never as empty', () async {
      final report = await StoredDataInspector(
        credentialStore: SecureCredentialStore(backend: _BrokenBackend()),
        aggregateStore: _BrokenStore(),
        syncStateRepository: _BrokenStore(),
      ).inspect();
      expect(report.credentialsStored, isNull);
      expect(report.sendersStored, isNull);
      expect(report.lastScanAt, isNull);
    });
  });
}

final class _BrokenBackend extends MemorySecureStorageBackend {
  @override
  Future<Map<String, String>> readAll() async => throw StateError('locked');
}

final class _BrokenStore implements SenderAggregateStore, SyncStateRepository {
  @override
  Future<void> clearAll() async {}

  @override
  Future<DateTime?> lastSyncedAt() async => throw StateError('unreadable');

  @override
  Future<SyncState?> load(String providerId, String folder) async => null;

  @override
  Future<List<SenderAggregate>> loadAll() async =>
      throw StateError('unreadable');

  @override
  Future<void> save(SyncState state) async {}

  @override
  Future<void> saveAll(List<SenderAggregate> aggregates) async {}
}
