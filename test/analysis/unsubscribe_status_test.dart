import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

import '../helpers/in_memory_local_data_store.dart';

MessageHeader _mail(int uid, DateTime date) => MessageHeader(
      uid: uid,
      fromAddress: 'Weekly <news@digest.example>',
      date: date,
      listId: '<weekly.digest.example>',
      listUnsubscribe: '<https://digest.example/u?t=8f3a9c2e7b1d4f6a9e0c>',
      listUnsubscribePost: 'List-Unsubscribe=One-Click',
    );

const _key = 'list:weekly.digest.example';
const _engine = InboxAnalysisEngine(useIsolate: false);

void main() {
  test('records round-trip through JSON with no URL or server text', () {
    final record = UnsubscribeRecord(
      status: UnsubscribeStatus.needsAttention,
      requestedAt: DateTime.utc(2026, 11, 25, 9),
      method: UnsubscribeMethod.oneClick,
      reason: UnsubscribeAttentionReason.serverRejected,
      httpStatus: 410,
    );
    final aggregate = SenderAggregate(
      senderAddress: 'news@digest.example',
      senderKey: _key,
      messageCount: 3,
      lastReceivedAt: DateTime.utc(2026, 11, 20),
      hasListUnsubscribe: true,
      hasOneClickUnsubscribe: true,
      unsubscribe: record,
    );
    final json = jsonEncode(aggregate.toJson());
    expect(json, isNot(contains('://')));
    expect(
      SenderAggregate.fromJson(jsonDecode(json) as Map<String, dynamic>),
      aggregate,
    );
    expect(
      jsonEncode(
        aggregate.copyWith(unsubscribe: UnsubscribeRecord.none).toJson(),
      ),
      isNot(contains('unsubscribe"')),
      reason: 'no record stored when there is no activity',
    );
  });

  group('status survives scans', () {
    late InMemoryLocalDataStore store;
    final requestedAt = DateTime.utc(2026, 11, 10, 12);

    Future<void> seedRequested() async {
      final first = await _engine.analyzeAndPersist(
        <MessageHeader>[
          _mail(1, DateTime.utc(2026, 11)),
          _mail(2, DateTime.utc(2026, 11, 8)),
        ],
        aggregateStore: store,
      );
      final requested = InboxAnalysisEngine.withUnsubscribeRecords(first, {
        _key: UnsubscribeRecord(
          status: UnsubscribeStatus.requested,
          requestedAt: requestedAt,
          method: UnsubscribeMethod.oneClick,
        ),
      });
      await store.saveAll(requested.aggregates);
    }

    setUp(() => store = InMemoryLocalDataStore());

    test('full scan, no mail after the request: stays Requested', () async {
      await seedRequested();
      final result = await _engine.analyzeAndPersist(
        <MessageHeader>[
          _mail(1, DateTime.utc(2026, 11)),
          _mail(2, DateTime.utc(2026, 11, 8)),
        ],
        aggregateStore: store,
      );
      expect(
        result.senders.single.unsubscribeRecord.status,
        UnsubscribeStatus.requested,
      );
      expect(
        (await store.loadAll()).single.unsubscribe.requestedAt,
        requestedAt,
      );
    });

    test('full scan with mail after the request: Still receiving', () async {
      await seedRequested();
      final result = await _engine.analyzeAndPersist(
        <MessageHeader>[
          _mail(1, DateTime.utc(2026, 11)),
          _mail(3, DateTime.utc(2026, 11, 15)),
        ],
        aggregateStore: store,
      );
      final record = result.senders.single.unsubscribeRecord;
      expect(record.status, UnsubscribeStatus.stillReceiving);
      expect(record.requestedAt, requestedAt);
      expect(
        (await store.loadAll()).single.unsubscribe.status,
        UnsubscribeStatus.stillReceiving,
      );
    });

    test('incremental merge with new mail after the request: Still receiving',
        () async {
      await seedRequested();
      final result = await _engine.analyzeAndPersist(
        <MessageHeader>[_mail(3, DateTime.utc(2026, 11, 15))],
        aggregateStore: store,
        mergeWithExisting: true,
      );
      expect(result.senders.single.messageCount, 3);
      expect(
        result.senders.single.unsubscribeRecord.status,
        UnsubscribeStatus.stillReceiving,
      );
    });

    test('mail dated before the request does not count', () async {
      await seedRequested();
      final result = await _engine.analyzeAndPersist(
        <MessageHeader>[_mail(3, DateTime.utc(2026, 11, 9))],
        aggregateStore: store,
        mergeWithExisting: true,
      );
      expect(
        result.senders.single.unsubscribeRecord.status,
        UnsubscribeStatus.requested,
      );
    });
  });

  test('Needs attention is never turned into Still receiving', () {
    final record = UnsubscribeRecord(
      status: UnsubscribeStatus.needsAttention,
      requestedAt: DateTime.utc(2026, 11),
      reason: UnsubscribeAttentionReason.noResponse,
    );
    expect(record.withMailReceivedAt(DateTime.utc(2026, 12)), record);
  });
}
