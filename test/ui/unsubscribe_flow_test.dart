import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_local_data_store.dart';

const _recipientTag = 'RECIPIENTTAG0001';

/// Fake mailbox: three senders with different unsubscribe options.
List<MessageHeader> _mailbox({bool newMailFromDigest = false}) {
  MessageHeader mail(
    int uid,
    String from,
    DateTime date, {
    String? list,
    String? unsub,
    String? post,
  }) =>
      MessageHeader(
        uid: uid,
        fromAddress: from,
        date: date,
        listId: list,
        listUnsubscribe: unsub,
        listUnsubscribePost: post,
      );
  return <MessageHeader>[
    for (var i = 0; i < 3; i++)
      mail(
        i + 1,
        'Weekly Digest <news@digest.example>',
        DateTime.utc(2026, 11, 1 + i),
        list: '<weekly.digest.example>',
        unsub: '<https://links.digest.example/u?t=$_recipientTag>',
        post: 'List-Unsubscribe=One-Click',
      ),
    for (var i = 0; i < 3; i++)
      mail(
        i + 10,
        'Shop Deals <deals@shop.example>',
        DateTime.utc(2026, 11, 2 + i),
        unsub: '<https://unsub.shop.example/p?t=$_recipientTag>',
      ),
    for (var i = 0; i < 3; i++)
      mail(
        i + 20,
        'City Bank <alerts@bank.example>',
        DateTime.utc(2026, 11, 3 + i),
      ),
    if (newMailFromDigest)
      mail(
        40,
        'Weekly Digest <news@digest.example>',
        DateTime.utc(2026, 11, 27),
        list: '<weekly.digest.example>',
        unsub: '<https://links.digest.example/u?t=$_recipientTag>',
        post: 'List-Unsubscribe=One-Click',
      ),
  ];
}

/// Fresh headers built from the same fake mailbox.
final class _FakeSource implements FreshUnsubscribeSource {
  @override
  Future<ParsedUnsubscribe?> fetch(SenderAnalysis sender) async {
    final newest = _mailbox()
        .where((m) => m.fromAddress.contains(sender.senderDomain))
        .last;
    return parseListUnsubscribe(
      newest.listUnsubscribe,
      newest.listUnsubscribePost,
    );
  }
}

final class _FakeOneClick implements OneClickRequester {
  final List<String> hosts = <String>[];
  @override
  Future<OneClickOutcome> send(Uri target) async {
    hosts.add(target.host);
    return const OneClickOutcome(OneClickResult.accepted, httpStatus: 202);
  }
}

final class _FakeLinkOpener implements LinkOpener {
  final List<Uri> opened = <Uri>[];
  @override
  Future<bool> openInAppBrowser(Uri url) async {
    opened.add(url);
    return true;
  }
}

Future<ReviewDashboardController> _pumpDashboard(
  WidgetTester tester, {
  required InMemoryLocalDataStore store,
  required Future<UnsubscribeSession> Function(
    List<SenderAnalysis>,
    Future<void> Function(Map<String, UnsubscribeRecord>),
  ) factory,
  List<MessageHeader> Function()? mailbox,
}) async {
  tester.view.physicalSize = const Size(393, 852) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final controller = ReviewDashboardController(
    aggregateStore: store,
    syncStateRepository: store,
    analysisEngine: const InboxAnalysisEngine(useIsolate: false),
    scanMailbox: () async => (mailbox ?? _mailbox)(),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ReviewScreen(
          controller: controller,
          unsubscribeSessionFactory: factory,
        ),
      ),
    ),
  );
  await controller.scanInbox();
  controller.openDashboard();
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  late InMemoryLocalDataStore store;
  late _FakeOneClick oneClick;
  late _FakeLinkOpener links;
  late int sessionsCreated;

  Future<UnsubscribeSession> factory(
    List<SenderAnalysis> senders,
    Future<void> Function(Map<String, UnsubscribeRecord>) onRecords,
  ) async {
    sessionsCreated++;
    return UnsubscribeSession(
      senders: senders,
      source: _FakeSource(),
      onRecords: onRecords,
      oneClickClient: oneClick,
      linkOpener: links,
      spacing: Duration.zero,
      now: () => DateTime.utc(2026, 11, 25, 10),
    );
  }

  setUp(() {
    store = InMemoryLocalDataStore();
    oneClick = _FakeOneClick();
    links = _FakeLinkOpener();
    sessionsCreated = 0;
  });

  Future<void> selectAll(
    WidgetTester tester,
    ReviewDashboardController controller,
  ) async {
    for (final sender in controller.senders) {
      controller.setSenderSelection(
        sender.senderKey,
        SenderSelectionState.unsubscribe,
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('confirmation sheet: count, methods, nothing deleted; cancel',
      (tester) async {
    final controller =
        await _pumpDashboard(tester, store: store, factory: factory);
    await selectAll(tester, controller);

    await tester.tap(find.byKey(const Key('review_sticky_proceed_button')));
    await tester.pumpAndSettle();

    expect(find.text('Unsubscribe from 3 senders?'), findsOneWidget);
    expect(
      find.text('One-click: 1 · Web link: 1 · Email: 0 · No option: 1'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('unsub_confirm_nothing_deleted')),
      findsOneWidget,
    );
    expect(find.textContaining('links.digest.example'), findsOneWidget);
    expect(find.textContaining('://'), findsNothing);
    expect(find.textContaining(_recipientTag), findsNothing);

    await tester.tap(find.byKey(const Key('unsub_confirm_cancel')));
    await tester.pumpAndSettle();
    expect(sessionsCreated, 0);
    expect(oneClick.hosts, isEmpty);
  });

  testWidgets('runs the batch, shows honest statuses, stores them',
      (tester) async {
    final controller =
        await _pumpDashboard(tester, store: store, factory: factory);
    await selectAll(tester, controller);

    await tester.tap(find.byKey(const Key('review_sticky_proceed_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unsub_confirm_proceed')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('unsub_results_page')), findsOneWidget);
    const digest = 'list:weekly.digest.example';
    const shop = 'domain:shop.example';
    const bank = 'domain:bank.example';

    // One-click 2xx is "Requested", not done.
    expect(
      tester.widget<Text>(find.byKey(const Key('unsub_status_$digest'))).data,
      'Requested',
    );
    expect(oneClick.hosts, <String>['links.digest.example']);

    // The link waits for a tap and shows only the host.
    expect(
      tester.widget<Text>(find.byKey(const Key('unsub_status_$shop'))).data,
      'Waiting for you',
    );
    expect(find.text('Open page on unsub.shop.example'), findsOneWidget);
    expect(links.opened, isEmpty);

    // No unsubscribe option: Needs attention with a clear reason and retry.
    expect(
      tester.widget<Text>(find.byKey(const Key('unsub_status_$bank'))).data,
      'Needs attention',
    );
    expect(
      find.text('Their latest email has no unsubscribe option.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('unsub_retry_$bank')), findsOneWidget);

    await tester.tap(find.byKey(const Key('unsub_open_$shop')));
    await tester.pumpAndSettle();
    expect(links.opened.single.host, 'unsub.shop.example');
    expect(
      tester.widget<Text>(find.byKey(const Key('unsub_status_$shop'))).data,
      'Opened link',
    );
    expect(
      find.text('Requested: 1 · Opened: 1 · Needs attention: 1'),
      findsOneWidget,
    );
    expect(find.textContaining('://'), findsNothing);
    expect(find.textContaining(_recipientTag), findsNothing);

    // Stored locally through the aggregate store, without URLs.
    final saved = {for (final a in await store.loadAll()) a.senderKey: a};
    expect(saved[digest]!.unsubscribe.status, UnsubscribeStatus.requested);
    expect(
      saved[digest]!.unsubscribe.requestedAt,
      DateTime.utc(2026, 11, 25, 10),
    );
    expect(saved[shop]!.unsubscribe.status, UnsubscribeStatus.openedLink);
    expect(saved[bank]!.unsubscribe.status, UnsubscribeStatus.needsAttention);
    expect(store.persistedJson, isNot(contains(_recipientTag)));
    expect(store.persistedJson, isNot(contains('://')));

    // Back on the dashboard: badges, and only Needs attention stays selected.
    await tester.tap(find.byKey(const Key('unsub_results_done')));
    await tester.pumpAndSettle();
    expect(controller.unsubscribeCount, 1);
    expect(
      controller.selectionFor(bank),
      SenderSelectionState.unsubscribe,
    );
    final badge = find.byKey(const Key('sender_unsub_status_$digest'));
    await tester.scrollUntilVisible(
      badge,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Requested · Nov 25, 2026'), findsOneWidget);
  });

  testWidgets('Scan again flags senders that emailed after the request',
      (tester) async {
    var newMail = false;
    final controller = await _pumpDashboard(
      tester,
      store: store,
      factory: factory,
      mailbox: () => _mailbox(newMailFromDigest: newMail),
    );
    const digest = 'list:weekly.digest.example';
    controller.setSenderSelection(digest, SenderSelectionState.unsubscribe);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('review_sticky_proceed_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unsub_confirm_proceed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unsub_results_done')));
    await tester.pumpAndSettle();

    // Still receiving is empty before the sender emails again.
    await tester.tap(find.byKey(const Key('review_still_receiving_button')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No sender has emailed you after a request. Scan again in a few '
        'days to check.',
      ),
      findsOneWidget,
    );

    // The sender emails again (Nov 27 > request Nov 25); Scan again.
    newMail = true;
    await tester.tap(find.byKey(const Key('still_receiving_rescan')));
    await tester.pumpAndSettle();
    expect(controller.stillReceivingSenders.single.senderKey, digest);

    await tester.tap(find.byKey(const Key('review_still_receiving_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('still_receiving_$digest')), findsOneWidget);
    expect(
      find.text('Requested Nov 25, 2026 · last email Nov 27, 2026'),
      findsOneWidget,
    );

    // Unsubscribe again re-selects the sender.
    await tester.tap(find.byKey(const Key('still_receiving_retry_$digest')));
    await tester.pumpAndSettle();
    expect(controller.selectionFor(digest), SenderSelectionState.unsubscribe);
    expect(
      (await store.loadAll())
          .firstWhere((a) => a.senderKey == digest)
          .unsubscribe
          .status,
      UnsubscribeStatus.stillReceiving,
    );
  });
}
