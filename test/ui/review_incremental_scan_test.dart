import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

import '../helpers/in_memory_local_data_store.dart';

const _providerId = 'gmail_imap';

final class _MemoryCredentialStore implements CredentialStore {
  @override
  Future<bool> hasAny() async => _values.isNotEmpty;

  final Map<String, ProviderCredentials> _values = {
    _providerId: const ProviderCredentials(
      email: 'me@gmail.com',
      secret: 'abcd-efgh-ijkl-mnop',
    ),
  };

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

/// Scripted mailbox mirroring ImapReaderService.fetchNewHeaders semantics:
/// returns messages with UID > checkpoint, or everything when there is no
/// checkpoint or UIDVALIDITY changed.
final class _ScriptedMailbox {
  int uidValidity = 5;
  final List<EmailMessage> messages = <EmailMessage>[];
  final List<SyncState> starts = <SyncState>[];
  bool cancelAfterFetch = false;

  void addNewsletter(int uid, DateTime date) {
    messages.add(
      EmailMessage(
        uid: uid,
        from: 'digest@news.example',
        fromDisplayName: 'Weekly News',
        subject: 'Issue $uid',
        date: date,
        headers: const <String, String>{
          'list-id': '<weekly.news.example>',
          'list-unsubscribe': '<https://news.example/unsub>',
        },
      ),
    );
  }

  Future<ImapFetchResult> fetch({
    required ImapConfig config,
    required SyncState start,
    required CancellationToken cancellationToken,
    required void Function(HeaderSyncProgress progress) onProgress,
  }) async {
    starts.add(start);
    final validityChanged =
        start.uidValidity != 0 && start.uidValidity != uidValidity;
    final fromUid =
        start.uidValidity == 0 || validityChanged ? 0 : start.lastSyncedUid;
    final batch = messages.where((m) => m.uid > fromUid).toList();
    final maxUid = messages.fold<int>(fromUid, (a, m) => math.max(a, m.uid));
    if (cancelAfterFetch) {
      cancellationToken.cancel();
    }
    return ImapFetchResult(
      messages: batch,
      syncState: start.copyWith(
        uidValidity: uidValidity,
        lastSyncedUid: maxUid,
        lastSyncedAt: DateTime.utc(2026, 11, 24),
      ),
    );
  }
}

void main() {
  late InMemoryLocalDataStore store;
  late _ScriptedMailbox mailbox;
  late ReviewDashboardController controller;

  setUp(() {
    store = InMemoryLocalDataStore();
    mailbox = _ScriptedMailbox();
    controller = ReviewDashboardController(
      aggregateStore: store,
      syncStateRepository: store,
      credentialStore: _MemoryCredentialStore(),
      analysisEngine: const InboxAnalysisEngine(useIsolate: false),
      activeProviderId: _providerId,
      initialHasCredentials: true,
      headerFetcher: mailbox.fetch,
    );
  });

  tearDown(() => controller.dispose());

  Future<int> savedCount() async {
    final saved = await store.loadAll();
    return saved.fold<int>(0, (sum, a) => sum + a.messageCount);
  }

  test('first scan is full; the next scan continues from the checkpoint',
      () async {
    for (var uid = 1; uid <= 3; uid++) {
      mailbox.addNewsletter(uid, DateTime.utc(2026, 10, uid));
    }
    await controller.scanInbox();
    expect(mailbox.starts.last.lastSyncedUid, 0);
    expect(await savedCount(), 3);
    expect((await store.load(_providerId, 'INBOX'))?.lastSyncedUid, 3);

    mailbox
      ..addNewsletter(4, DateTime.utc(2026, 11, 2))
      ..addNewsletter(5, DateTime.utc(2026, 11, 9));
    await controller.scanInbox();

    expect(mailbox.starts.last.lastSyncedUid, 3, reason: 'incremental');
    expect(await savedCount(), 5, reason: '3 saved + 2 new, merged');
    final sender = (await store.loadAll()).single;
    expect(sender.firstReceivedAt, DateTime.utc(2026, 10));
    expect(sender.lastReceivedAt, DateTime.utc(2026, 11, 9));
    expect(controller.senders.single.messageCount, 5);
    expect((await store.load(_providerId, 'INBOX'))?.lastSyncedUid, 5);
  });

  test('an incremental scan with no new mail changes nothing', () async {
    mailbox
      ..addNewsletter(1, DateTime.utc(2026, 10))
      ..addNewsletter(2, DateTime.utc(2026, 10, 8));
    await controller.scanInbox();
    await controller.scanInbox();
    await controller.scanInbox();
    expect(await savedCount(), 2);
  });

  test('a UIDVALIDITY change triggers a full re-fetch that replaces totals',
      () async {
    mailbox
      ..addNewsletter(1, DateTime.utc(2026, 10))
      ..addNewsletter(2, DateTime.utc(2026, 10, 8));
    await controller.scanInbox();

    mailbox.uidValidity = 6;
    await controller.scanInbox();

    expect(mailbox.starts.last.uidValidity, 5);
    expect(await savedCount(), 2, reason: 'replaced, not double-counted');
  });

  test('after requireFullScan the next scan starts over and keeps edits',
      () async {
    mailbox
      ..addNewsletter(1, DateTime.utc(2026, 10))
      ..addNewsletter(2, DateTime.utc(2026, 10, 8));
    await controller.scanInbox();
    final key = controller.senders.single.senderKey;
    await controller.updateSenderCategory(key, SenderCategory.forums);

    controller.requireFullScan();
    await controller.scanInbox();

    expect(mailbox.starts.last.lastSyncedUid, 0);
    expect(await savedCount(), 2);
    expect(
      (await store.loadAll()).single.userCategoryOverride,
      SenderCategory.forums,
    );

    mailbox.addNewsletter(3, DateTime.utc(2026, 10, 15));
    await controller.scanInbox();
    expect(mailbox.starts.last.lastSyncedUid, 2, reason: 'incremental again');
    expect(await savedCount(), 3);
  });

  test('cancelling after the fetch saves neither totals nor the checkpoint',
      () async {
    mailbox.addNewsletter(1, DateTime.utc(2026, 10));
    await controller.scanInbox();

    mailbox
      ..addNewsletter(2, DateTime.utc(2026, 10, 8))
      ..cancelAfterFetch = true;
    await controller.scanInbox();

    expect(controller.scanIssue, ReviewScanIssue.cancelled);
    expect(await savedCount(), 1);
    expect((await store.load(_providerId, 'INBOX'))?.lastSyncedUid, 1);

    mailbox.cancelAfterFetch = false;
    await controller.scanInbox();
    expect(mailbox.starts.last.lastSyncedUid, 1);
    expect(await savedCount(), 2, reason: 'message 2 counted exactly once');
  });
}
