import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_guide_assets.dart';
import '../helpers/in_memory_local_data_store.dart';

double _contrastRatio(Color foreground, Color background) {
  double linear(double channel) {
    if (channel <= 0.03928) {
      return channel / 12.92;
    }
    return math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }

  double luminance(Color c) {
    return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
  }

  final l1 = luminance(foreground);
  final l2 = luminance(background);
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

List<MessageHeader> _sampleHeaders() {
  return <MessageHeader>[
    // Newsletters: Substack (20 emails, One-click, 10/mo -> noisiest)
    for (var i = 0; i < 20; i++)
      MessageHeader(
        uid: 100 + i,
        fromAddress: 'digest@substack.com',
        fromDisplayName: 'Tech Dispatch',
        subject: 'Weekly newsletter edition $i',
        date: DateTime.utc(2026, 9, 1 + (i % 28)).add(
          Duration(days: (i ~/ 10) * 30),
        ),
        listId: '<tech-dispatch.substack.com>',
        listUnsubscribe:
            '<https://substack.com/unsub/$i>, <mailto:unsub@substack.com>',
        listUnsubscribePost: 'List-Unsubscribe=One-Click',
      ),
    // Promotions: ShopDeals (12 emails, https)
    for (var i = 0; i < 12; i++)
      MessageHeader(
        uid: 200 + i,
        fromAddress: 'deals@shopdeals.example',
        fromDisplayName: 'ShopDeals',
        subject: 'Flash sale 50% off coupon #$i',
        date: DateTime.utc(2026, 9, 5 + i),
        listUnsubscribe: '<https://shopdeals.example/unsubscribe>',
      ),
    // Promotions: GearOutlet (6 emails, mailto)
    for (var i = 0; i < 6; i++)
      MessageHeader(
        uid: 300 + i,
        fromAddress: 'promo@gearoutlet.example',
        fromDisplayName: 'Gear Outlet',
        subject: 'Clearance offer $i',
        date: DateTime.utc(2026, 10, 2 + i),
        listUnsubscribe: '<mailto:leave@gearoutlet.example>',
      ),
    // Newsletters: DevWeekly (8 emails, One-click)
    for (var i = 0; i < 8; i++)
      MessageHeader(
        uid: 400 + i,
        fromAddress: 'news@devweekly.org',
        fromDisplayName: 'Dev Weekly',
        subject: 'Issue $i',
        date: DateTime.utc(2026, 10, 10 + i),
        listId: '<issues.devweekly.org>',
        listUnsubscribe: '<https://devweekly.org/unsub>',
        listUnsubscribePost: 'List-Unsubscribe=One-Click',
      ),
    // Finance: Chase Bank (3 emails, none)
    for (var i = 0; i < 3; i++)
      MessageHeader(
        uid: 500 + i,
        fromAddress: 'alerts@chase.example',
        fromDisplayName: 'Chase Alerts',
        subject: 'Your monthly statement $i',
        date: DateTime.utc(2026, 10, 15 + i),
      ),
    // Social: CommunityHub (5 emails, https, most recent)
    for (var i = 0; i < 5; i++)
      MessageHeader(
        uid: 600 + i,
        fromAddress: 'notify@communityhub.social',
        fromDisplayName: 'Community Hub',
        subject: 'New follower activity $i',
        date: DateTime.utc(2026, 10, 20 + i),
        listUnsubscribe: '<https://communityhub.social/optout>',
      ),
  ];
}

InboxAnalysisResult _sampleResult() {
  final senders = <SenderAnalysis>[
    SenderAnalysis(
      senderKey: 'list:tech-dispatch.substack.com',
      primaryAddress: 'digest@substack.com',
      senderDomain: 'substack.com',
      listId: 'tech-dispatch.substack.com',
      displayName: 'Tech Dispatch',
      messageCount: 20,
      firstSeen: DateTime.utc(2026, 9, 2),
      lastSeen: DateTime.utc(2026, 10, 20),
      emailsPerMonth: 12.5,
      unsubscribeInfo: ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.oneClick,
        httpsUrls: <Uri>[Uri.parse('https://substack.com/unsub')],
        hasOneClickPost: true,
      ),
      detectedCategory: SenderCategory.newsletters,
      confidence: 0.92,
      noiseContribution: 15.2,
    ),
    SenderAnalysis(
      senderKey: 'domain:shopdeals.example',
      primaryAddress: 'deals@shopdeals.example',
      senderDomain: 'shopdeals.example',
      displayName: 'ShopDeals',
      messageCount: 12,
      firstSeen: DateTime.utc(2026, 9, 5),
      lastSeen: DateTime.utc(2026, 10, 18),
      emailsPerMonth: 12.0,
      unsubscribeInfo: ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.https,
        httpsUrls: <Uri>[Uri.parse('https://shopdeals.example/unsubscribe')],
      ),
      detectedCategory: SenderCategory.promotions,
      confidence: 0.88,
      noiseContribution: 16.5,
    ),
    SenderAnalysis(
      senderKey: 'list:issues.devweekly.org',
      primaryAddress: 'news@devweekly.org',
      senderDomain: 'devweekly.org',
      listId: 'issues.devweekly.org',
      displayName: 'Dev Weekly',
      messageCount: 8,
      firstSeen: DateTime.utc(2026, 10, 2),
      lastSeen: DateTime.utc(2026, 10, 22),
      emailsPerMonth: 8.0,
      unsubscribeInfo: ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.oneClick,
        httpsUrls: <Uri>[Uri.parse('https://devweekly.org/unsub')],
        hasOneClickPost: true,
      ),
      detectedCategory: SenderCategory.newsletters,
      confidence: 0.9,
      noiseContribution: 9.6,
    ),
    SenderAnalysis(
      senderKey: 'domain:gearoutlet.example',
      primaryAddress: 'promo@gearoutlet.example',
      senderDomain: 'gearoutlet.example',
      displayName: 'Gear Outlet',
      messageCount: 6,
      firstSeen: DateTime.utc(2026, 10, 2),
      lastSeen: DateTime.utc(2026, 10, 12),
      emailsPerMonth: 6.0,
      unsubscribeInfo: ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.mailto,
        mailtoUris: <Uri>[Uri.parse('mailto:leave@gearoutlet.example')],
      ),
      detectedCategory: SenderCategory.promotions,
      confidence: 0.82,
      noiseContribution: 8.8,
    ),
    SenderAnalysis(
      senderKey: 'domain:communityhub.social',
      primaryAddress: 'notify@communityhub.social',
      senderDomain: 'communityhub.social',
      displayName: 'Community Hub',
      messageCount: 5,
      firstSeen: DateTime.utc(2026, 10, 15),
      lastSeen: DateTime.utc(2026, 10, 25),
      emailsPerMonth: 5.0,
      unsubscribeInfo: ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.https,
        httpsUrls: <Uri>[Uri.parse('https://communityhub.social/optout')],
      ),
      detectedCategory: SenderCategory.social,
      confidence: 0.85,
      noiseContribution: 6.9,
    ),
    SenderAnalysis(
      senderKey: 'domain:chase.example',
      primaryAddress: 'alerts@chase.example',
      senderDomain: 'chase.example',
      displayName: 'Chase Alerts',
      messageCount: 3,
      firstSeen: DateTime.utc(2026, 8, 10),
      lastSeen: DateTime.utc(2026, 10, 17),
      emailsPerMonth: 1.5,
      unsubscribeInfo: const ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.none,
      ),
      detectedCategory: SenderCategory.finance,
      confidence: 0.95,
      noiseContribution: 1.1,
    ),
  ];

  final aggregates = <SenderAggregate>[
    for (final s in senders) s.toAggregate(),
  ];

  return InboxAnalysisResult(
    totalMessages: 54,
    senders: senders,
    topNoisiestSenders: senders.take(5).toList(growable: false),
    noiseScore: 58,
    noiseLevel: InboxNoiseLevel.noisy,
    aggregates: aggregates,
    ranInIsolate: false,
    analyzedAt: DateTime.utc(2026, 10, 25),
  );
}

InboxAnalysisResult _largeResult({int senderCount = 1500}) {
  final senders = <SenderAnalysis>[];
  final aggregates = <SenderAggregate>[];
  for (var i = 0; i < senderCount; i++) {
    final category = SenderCategory.values[i % SenderCategory.values.length];
    final sender = SenderAnalysis(
      senderKey: 'domain:sender$i.example',
      primaryAddress: 'hello@sender$i.example',
      senderDomain: 'sender$i.example',
      displayName: 'Sender Number $i',
      messageCount: 35 + (i % 40),
      firstSeen: DateTime.utc(2026),
      lastSeen: DateTime.utc(2026, 10, 1 + (i % 27)),
      emailsPerMonth: 12.0 + (i % 15),
      unsubscribeInfo: ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.oneClick,
        httpsUrls: <Uri>[Uri.parse('https://sender$i.example/unsub')],
        hasOneClickPost: true,
      ),
      detectedCategory: category,
      confidence: 0.9,
      noiseContribution: 20.0 - (i * 0.005),
    );
    senders.add(sender);
    aggregates.add(sender.toAggregate());
  }

  return InboxAnalysisResult(
    totalMessages: 55000,
    senders: senders,
    topNoisiestSenders: senders.take(10).toList(growable: false),
    noiseScore: 84,
    noiseLevel: InboxNoiseLevel.overwhelming,
    aggregates: aggregates,
    ranInIsolate: false,
    analyzedAt: DateTime.utc(2026, 10, 28),
  );
}

final class _FakeConnectionTester implements MailboxConnectionTester {
  @override
  Future<void> testAndSave({
    required ProviderGuide guide,
    required String email,
    required String appPassword,
  }) async {}
}

final class _NoOpLinkOpener implements LinkOpener {
  @override
  Future<bool> openInAppBrowser(Uri url) async => true;
}

final class _FakeCredentialStore implements CredentialStore {
  @override
  Future<bool> hasAny() async => _items.isNotEmpty;

  final Map<String, ProviderCredentials> _items =
      <String, ProviderCredentials>{};

  @override
  Future<void> clearAll() async {
    _items.clear();
  }

  @override
  Future<void> delete(String providerId) async {
    _items.remove(providerId);
  }

  @override
  Future<ProviderCredentials?> read(String providerId) async =>
      _items[providerId];

  @override
  Future<void> write(
    String providerId,
    ProviderCredentials credentials,
  ) async {
    _items[providerId] = credentials;
  }
}

Widget _wrapScreen(
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: themeMode,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SafeArea(child: child)),
  );
}

/// Scrolls the review dashboard's vertical list until [finder] is built and
/// visible.
///
/// Sender rows live in a lazy SliverList below a tall header, so rows that
/// start outside the viewport plus cache extent are not built yet and
/// `ensureVisible` cannot reach them.
Future<void> _scrollToSender(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
        )
        .first,
  );
  await tester.pumpAndSettle();
}

/// Scrolls back to a header control (search, sort) after the test has
/// scrolled down into the sender list, where the header is offstage.
Future<void> _scrollToHeader(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key, skipOffstage: false));
  await tester.pumpAndSettle();
}

void main() {
  group('Step 5 ReviewDashboardController', () {
    test('enters summary after first scan and computes metrics', () async {
      final controller = ReviewDashboardController(
        analysisEngine: const InboxAnalysisEngine(useIsolate: false),
        scanMailbox: () async => _sampleHeaders(),
      );
      addTearDown(controller.dispose);

      expect(controller.stage, ReviewFlowStage.empty);

      await controller.scanInbox();

      expect(controller.stage, ReviewFlowStage.summary);
      expect(controller.hasResults, isTrue);
      expect(controller.senders.length, 6);
      expect(controller.subscriptionsFound, 5);
      expect(controller.topFiveSenders.length, 5);
      expect(controller.noiseScore, greaterThan(0));
      expect(controller.totalMonthlyEmails, greaterThan(0));

      controller.openDashboard();
      expect(controller.stage, ReviewFlowStage.dashboard);
    });

    test('filters by category, search query, and sorts cleanly', () {
      final controller = ReviewDashboardController(
        initialResult: _sampleResult(),
        initialStage: ReviewFlowStage.dashboard,
      );
      addTearDown(controller.dispose);

      expect(
        controller.categoryCounts[SenderCategory.newsletters],
        2,
      );
      expect(
        controller.categoryCounts[SenderCategory.promotions],
        2,
      );

      controller.setCategoryFilter(SenderCategory.newsletters);
      expect(controller.filteredSenders.length, 2);

      controller.setSearchQuery('substack');
      expect(controller.filteredSenders.length, 1);
      expect(controller.filteredSenders.single.displayName, 'Tech Dispatch');

      controller.clearFilters();
      expect(controller.filteredSenders.length, 6);

      controller.setSortOption(SenderSortOption.alphabetical);
      expect(controller.filteredSenders.first.displayName, 'Chase Alerts');

      controller.setSortOption(SenderSortOption.mostMessages);
      expect(controller.filteredSenders.first.displayName, 'Tech Dispatch');

      controller.setSortOption(SenderSortOption.mostRecent);
      expect(controller.filteredSenders.first.displayName, 'Community Hub');

      controller.setSortOption(SenderSortOption.highestFrequency);
      expect(controller.filteredSenders.first.emailsPerMonth, 12.5);
    });

    test('keep 1-2 favourites and bulk-select rest per category', () {
      final controller = ReviewDashboardController(
        initialResult: _sampleResult(),
        initialStage: ReviewFlowStage.dashboard,
      );
      addTearDown(controller.dispose);

      controller.setCategoryFilter(SenderCategory.newsletters);
      controller.toggleKeep('list:tech-dispatch.substack.com');

      expect(controller.keptCountForCategory(SenderCategory.newsletters), 1);
      expect(
        controller.remainingCountForCategory(SenderCategory.newsletters),
        1,
      );

      final updated = controller.bulkSelectRestToUnsubscribe();
      expect(updated, 1);
      expect(controller.keepCount, 1);
      expect(controller.unsubscribeCount, 1);
      expect(
        controller.selectionFor('list:tech-dispatch.substack.com'),
        SenderSelectionState.keep,
      );
      expect(
        controller.selectionFor('list:issues.devweekly.org'),
        SenderSelectionState.unsubscribe,
      );

      controller.clearUnsubscribeSelections();
      expect(controller.unsubscribeCount, 0);
      expect(controller.keepCount, 1);
    });

    test('persists category override without subjects or bodies', () async {
      final tempDir = await Directory.systemTemp.createTemp('inbox_review_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final store = FileLocalDataStore(tempDir);
      final controller = ReviewDashboardController(
        aggregateStore: store,
        analysisEngine: const InboxAnalysisEngine(useIsolate: false),
        scanMailbox: () async => _sampleHeaders(),
      );
      addTearDown(controller.dispose);

      await controller.scanInbox();
      await controller.updateSenderCategory(
        'domain:shopdeals.example',
        SenderCategory.newsletters,
      );

      final reloaded = ReviewDashboardController(
        aggregateStore: store,
        analysisEngine: const InboxAnalysisEngine(useIsolate: false),
      );
      addTearDown(reloaded.dispose);

      await reloaded.loadFromAggregateStore();
      expect(reloaded.stage, ReviewFlowStage.dashboard);
      final matched = reloaded.senders.firstWhere(
        (s) => s.senderKey == 'domain:shopdeals.example',
      );
      expect(matched.effectiveCategory, SenderCategory.newsletters);
      expect(matched.isUserOverridden, isTrue);

      final rawJson = await File(
        '${tempDir.path}/inbox_reset_state.json',
      ).readAsString();
      expect(rawJson, isNot(contains('Flash sale 50% off')));
      expect(rawJson, isNot(contains('Weekly newsletter')));
    });

    test('analyzes 50k+ headers in isolate for step 5 review', () async {
      final headers = <MessageHeader>[
        for (var i = 0; i < 50040; i++)
          MessageHeader(
            uid: i + 1,
            fromAddress: 'mail@list${i % 1500}.example',
            fromDisplayName: 'Sender ${i % 1500}',
            subject: 'Campaign $i',
            date: DateTime.utc(2026, 8, 1 + (i % 28)),
            listUnsubscribe: '<https://list${i % 1500}.example/unsub>',
            listUnsubscribePost: 'List-Unsubscribe=One-Click',
          ),
      ];

      final controller = ReviewDashboardController(
        scanMailbox: () async => headers,
      );
      addTearDown(controller.dispose);

      await controller.scanInbox();

      expect(controller.stage, ReviewFlowStage.summary);
      expect(controller.senders.length, 1500);
      expect(controller.topFiveSenders.length, 5);
      expect(controller.result?.totalMessages, 50040);
      expect(controller.result?.ranInIsolate, isTrue);
    });
  });

  group('Step 5 Scan Summary & Review UI', () {
    testWidgets('renders free scan summary and enters dashboard', (
      tester,
    ) async {
      final controller = ReviewDashboardController(
        initialResult: _sampleResult(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapScreen(ReviewScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Free Scan Summary'), findsOneWidget);
      expect(find.text('Subscriptions found'), findsOneWidget);
      expect(find.bySemanticsLabel('Subscriptions found: 5'), findsOneWidget);
      expect(find.text('58 / 100'), findsOneWidget);
      expect(find.text('Top 5 noisiest senders'), findsOneWidget);
      expect(find.text('ShopDeals'), findsOneWidget);
      expect(find.text('Chase Alerts'), findsNothing);

      await tester.tap(find.byKey(const Key('scan_summary_review_button')));
      await tester.pumpAndSettle();

      expect(controller.stage, ReviewFlowStage.dashboard);
      expect(find.text('Review Senders'), findsOneWidget);
      expect(find.text('Still receiving'), findsWidgets);
      expect(find.text('Delete my account'), findsWidgets);
    });

    testWidgets('shows loading skeleton then empty state safely', (
      tester,
    ) async {
      final controller = ReviewDashboardController();
      addTearDown(controller.dispose);
      controller.beginLoading();

      await tester.pumpWidget(
        _wrapScreen(ReviewScreen(controller: controller)),
      );
      await tester.pump();

      expect(find.byType(ReviewLoadingSkeleton), findsOneWidget);
      expect(
        find.text('Scanning headers and grouping senders on your device'),
        findsOneWidget,
      );

      controller.reset();
      await tester.pumpAndSettle();
      expect(find.text('Review Senders'), findsOneWidget);
    });

    testWidgets('supports tabs, search, sort, category edit, and actions', (
      tester,
    ) async {
      final store = InMemoryLocalDataStore();
      final result = _sampleResult();
      await store.saveAll(result.aggregates);

      final controller = ReviewDashboardController(
        aggregateStore: store,
        initialResult: result,
        initialStage: ReviewFlowStage.dashboard,
      );
      addTearDown(controller.dispose);

      var stillReceivingCalls = 0;
      SenderAnalysis? deletionTarget;

      await tester.pumpWidget(
        _wrapScreen(
          ReviewScreen(
            controller: controller,
            onOpenStillReceiving: () {
              stillReceivingCalls += 1;
            },
            onOpenDeletionGuide: (sender) {
              deletionTarget = sender;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Senders found'), findsOneWidget);
      expect(find.text('Emails / month'), findsOneWidget);

      // Prominent entry points are immediately tappable.
      await tester.tap(find.byKey(const Key('review_still_receiving_button')));
      await tester.pumpAndSettle();
      expect(stillReceivingCalls, 1);

      await tester.tap(find.byKey(const Key('review_delete_account_button')));
      await tester.pumpAndSettle();
      expect(deletionTarget, isNull);

      // Sender displays volume, frequency, last seen, and unsub method.
      await _scrollToSender(tester, find.text('20 emails'));
      expect(find.text('20 emails'), findsOneWidget);
      // 12.5/mo is shown rounded: rates >= 10 display as whole numbers.
      expect(find.text('13/mo'), findsOneWidget);
      expect(find.text('Last: Oct 20, 2026'), findsOneWidget);
      expect(find.text('One-click'), findsWidgets);

      // Search and filtered empty state recovery.
      await _scrollToHeader(tester, const Key('review_search_field'));
      await tester.enterText(
        find.byKey(const Key('review_search_field')),
        'zzz-no-match',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching senders'), findsOneWidget);

      await tester.tap(find.byKey(const Key('review_clear_filters_button')));
      await tester.pumpAndSettle();
      expect(find.text('ShopDeals'), findsOneWidget);

      // Sort dropdown changes ordering cleanly.
      await _scrollToHeader(tester, const Key('review_sort_dropdown'));
      final sortDropdown = find.byKey(const Key('review_sort_dropdown'));
      await tester.tap(sortDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name A–Z').last);
      await tester.pumpAndSettle();
      expect(controller.sortOption, SenderSortOption.alphabetical);

      // Edit category via bottom sheet and persist override.
      final categoryBtn = find.byKey(
        const Key('sender_category_btn_domain:chase.example'),
      );
      await _scrollToSender(tester, categoryBtn);
      await tester.tap(categoryBtn);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('category_picker_option_travel')),
      );
      await tester.pumpAndSettle();

      final saved = await store.loadAll();
      final chaseSaved = saved.firstWhere(
        (a) => a.senderKey == 'domain:chase.example',
      );
      expect(chaseSaved.userCategoryOverride, SenderCategory.travel);

      // Per-sender Delete my account button passes that sender.
      final senderDeleteBtn = find.byKey(
        const Key('sender_delete_btn_domain:chase.example'),
      );
      await _scrollToSender(tester, senderDeleteBtn);
      await tester.tap(senderDeleteBtn);
      await tester.pumpAndSettle();
      expect(deletionTarget?.senderKey, 'domain:chase.example');
    });

    testWidgets('keep 1-2, bulk-select rest, and sticky bar counts', (
      tester,
    ) async {
      final controller = ReviewDashboardController(
        initialResult: _sampleResult(),
        initialStage: ReviewFlowStage.dashboard,
      );
      addTearDown(controller.dispose);

      List<SenderAnalysis>? handedOff;

      await tester.pumpWidget(
        _wrapScreen(
          ReviewScreen(
            controller: controller,
            onProceedUnsubscribe: (selected) {
              handedOff = selected;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('category_tab_newsletters')));
      await tester.pumpAndSettle();

      final keepSubstack = find.byKey(
        const Key('sender_keep_btn_list:tech-dispatch.substack.com'),
      );
      await _scrollToSender(tester, keepSubstack);
      await tester.tap(keepSubstack);
      await tester.pumpAndSettle();

      final bulkBtn = find.byKey(
        const Key('review_bulk_select_rest_button'),
      );
      await tester.ensureVisible(bulkBtn);
      await tester.tap(bulkBtn);
      await tester.pumpAndSettle();

      expect(find.text('1 to unsubscribe'), findsOneWidget);
      expect(find.text('1 kept'), findsOneWidget);
      expect(find.text('Unsubscribe (1)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('review_sticky_proceed_button')));
      await tester.pumpAndSettle();

      expect(handedOff, isNotNull);
      expect(handedOff!.single.senderKey, 'list:issues.devweekly.org');

      await tester.tap(find.byKey(const Key('review_sticky_clear_button')));
      await tester.pumpAndSettle();
      expect(find.text('0 to unsubscribe'), findsOneWidget);
      expect(find.text('1 kept'), findsOneWidget);
    });

    testWidgets('keeps large sender lists lazy in SliverList.builder', (
      tester,
    ) async {
      final controller = ReviewDashboardController(
        initialResult: _largeResult(),
        initialStage: ReviewFlowStage.dashboard,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapScreen(ReviewScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      // 1,500 senders loaded, yet SliverList.builder builds only viewport rows.
      expect(find.text('1500'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(find.text('Sender Number 0'), findsOneWidget);
      expect(find.text('Sender Number 1499'), findsNothing);
      final builtTiles = tester.widgetList<Card>(find.byType(Card)).length;
      expect(builtTiles, lessThan(20));
    });

    testWidgets(
        'AppShell launches scan on Continue to Review and resets on wipe',
        (tester) async {
      final store = InMemoryLocalDataStore();
      final session = OnboardingSessionController(
        credentialStore: _FakeCredentialStore(),
        progressStore: InMemoryWizardProgressStore(),
        aggregateStore: store,
        syncStateRepository: store,
      );
      addTearDown(session.dispose);

      await tester.pumpWidget(
        InboxResetApp(
          guideRepository: GuideRepository(),
          progressStore: InMemoryWizardProgressStore(),
          linkOpener: _NoOpLinkOpener(),
          connectionTester: _FakeConnectionTester(),
          sessionController: session,
          aggregateStore: store,
          analysisEngine: const InboxAnalysisEngine(useIsolate: false),
          scanMailbox: () async => _sampleHeaders(),
        ),
      );

      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.text('Gmail').evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      final gmailTile = find.byKey(const Key('provider_tile_gmail_imap'));
      await tester.ensureVisible(gmailTile);
      await tester.tap(gmailTile);
      await tester.pumpAndSettle();
      final startBtn = find.byKey(const Key('start_setup_button'));
      await tester.ensureVisible(startBtn);
      await tester.tap(startBtn);
      await tester.pumpAndSettle();

      final nextBtn = find.byKey(const Key('wizard_done_next_button'));
      while (nextBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(nextBtn);
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();
      }

      final emailField = find.byKey(const Key('wizard_input_email_field'));
      await tester.ensureVisible(emailField);
      await tester.enterText(emailField, 'user@gmail.com');
      final passwordField = find.byKey(
        const Key('wizard_input_password_field'),
      );
      await tester.ensureVisible(passwordField);
      await tester.enterText(passwordField, 'abcd-efgh-ijkl-mnop');
      final testBtn = find.byKey(const Key('wizard_test_connection_button'));
      await tester.ensureVisible(testBtn);
      await tester.tap(testBtn);
      await tester.pumpAndSettle();

      final goReviewBtn = find.byKey(const Key('wizard_go_to_review_button'));
      await tester.ensureVisible(goReviewBtn);
      await tester.tap(goReviewBtn);
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.text('Free Scan Summary').evaluate().isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(find.text('Free Scan Summary'), findsOneWidget);
      expect(
        find.byKey(const Key('scan_summary_review_button')),
        findsOneWidget,
      );
      expect(await store.loadAll(), isNotEmpty);

      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      final wipeBtn = find.byKey(const Key('finish_wipe_local_data_button'));
      await tester.ensureVisible(wipeBtn);
      await tester.tap(wipeBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('wipe_confirm_dialog_confirm')));
      await tester.pumpAndSettle();
      expect(await store.loadAll(), isEmpty);

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Review Senders'), findsOneWidget);
    });

    testWidgets(
        'meets tap target, semantics, dark theme, and WCAG AA contrast rules',
        (tester) async {
      final light = AppTheme.light().colorScheme;
      final dark = AppTheme.dark().colorScheme;

      for (final scheme in <ColorScheme>[light, dark]) {
        for (final level in InboxNoiseLevel.values) {
          final pair = noiseBadgeColors(scheme, level);
          expect(
            _contrastRatio(pair.foreground, pair.background),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(
          _contrastRatio(
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(
            scheme.onTertiaryContainer,
            scheme.tertiaryContainer,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrastRatio(scheme.onSurface, scheme.surfaceContainerHighest),
          greaterThanOrEqualTo(4.5),
        );
      }

      final semantics = tester.ensureSemantics();
      try {
        final controller = ReviewDashboardController(
          initialResult: _sampleResult(),
          initialStage: ReviewFlowStage.dashboard,
        );
        addTearDown(controller.dispose);
        controller.toggleUnsubscribe('list:tech-dispatch.substack.com');

        await tester.pumpWidget(
          _wrapScreen(
            ReviewScreen(controller: controller),
            themeMode: ThemeMode.dark,
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
        'sender cards open Still receiving and the Delete-account panel', (
      tester,
    ) async {
      final controller = ReviewDashboardController(
        initialResult: _sampleResult(),
        initialStage: ReviewFlowStage.dashboard,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          ReviewScreen(
            controller: controller,
            deletionGuideRepository: testDeletionGuideRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final stillBtn = find.byKey(
        const Key('sender_still_receiving_btn_domain:chase.example'),
      );
      // Sender rows are built lazily: scroll them into existence first.
      await _scrollToSender(tester, stillBtn);
      await tester.tap(stillBtn);
      await tester.pumpAndSettle();
      // Step 6: the per-sender button opens the Still receiving view with
      // this sender's status.
      expect(find.byKey(const Key('still_receiving_sheet')), findsOneWidget);
      expect(
        find.text("You haven't unsubscribed from this sender yet."),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10)); // Dismiss the sheet.
      await tester.pumpAndSettle();

      final deleteBtn = find.byKey(
        const Key('sender_delete_btn_domain:chase.example'),
      );
      await _scrollToSender(tester, deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      // Step 7: the Delete-account panel; no guide for this sender yet.
      expect(find.byKey(const Key('delete_panel')), findsOneWidget);
      expect(find.text('No guide for chase.example yet'), findsOneWidget);
      // Users never see internal roadmap step numbers.
      expect(find.textContaining(RegExp(r'Step \d')), findsNothing);
    });

    testWidgets('enables Scan only when credentials are stored', (
      tester,
    ) async {
      final credStore = _FakeCredentialStore();
      final controller = ReviewDashboardController(
        credentialStore: credStore,
        analysisEngine: const InboxAnalysisEngine(useIsolate: false),
        scanMailbox: () async => _sampleHeaders(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapScreen(ReviewScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      final scanBtn = find.byKey(const Key('review_scan_inbox_button'));
      expect(scanBtn, findsOneWidget);
      expect(tester.widget<FilledButton>(scanBtn).onPressed, isNull);
      expect(
        find.byKey(const Key('review_scan_connect_prompt')),
        findsOneWidget,
      );

      await credStore.write(
        'gmail_imap',
        const ProviderCredentials(
          email: 'user@gmail.com',
          secret: 'abcd-efgh-ijkl-mnop',
          host: 'imap.gmail.com',
        ),
      );
      await controller.refreshCredentialStatus();
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(scanBtn).onPressed, isNotNull);
      expect(
        find.byKey(const Key('review_scan_connect_prompt')),
        findsNothing,
      );
    });

    testWidgets('shows scan progress indicator and supports Cancel', (
      tester,
    ) async {
      final completer = Completer<List<MessageHeader>>();
      final controller = ReviewDashboardController(
        // In-memory store: real file I/O cannot complete inside testWidgets.
        aggregateStore: InMemoryLocalDataStore(),
        analysisEngine: const InboxAnalysisEngine(useIsolate: false),
        scanMailboxProgress: (token, onProgress) {
          onProgress(
            const HeaderSyncProgress(
              folder: 'INBOX',
              fetchedCount: 25,
              totalEstimated: 100,
            ),
          );
          return completer.future;
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapScreen(ReviewScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('review_scan_inbox_button')));
      await tester.pump();

      expect(
        find.byKey(const Key('review_scan_progress_indicator')),
        findsOneWidget,
      );
      expect(find.text('Scanned 25 of 100 messages'), findsOneWidget);

      final cancelBtn = find.byKey(const Key('review_scan_cancel_button'));
      expect(cancelBtn, findsOneWidget);
      await tester.tap(cancelBtn);
      await tester.pumpAndSettle();

      expect(controller.stage, ReviewFlowStage.empty);
      expect(
        find.byKey(const Key('review_scan_cancelled_notice')),
        findsOneWidget,
      );
      if (!completer.isCompleted) {
        completer.complete(const <MessageHeader>[]);
      }
      await tester.pumpAndSettle();
    });

    testWidgets(
        'shows friendly no-results, offline, and expired password states', (
      tester,
    ) async {
      var mode = 'empty';
      var reconnectTapped = 0;

      final controller = ReviewDashboardController(
        // In-memory store: real file I/O cannot complete inside testWidgets.
        aggregateStore: InMemoryLocalDataStore(),
        analysisEngine: const InboxAnalysisEngine(useIsolate: false),
        scanMailbox: () async {
          if (mode == 'offline') {
            throw const NetworkError('Socket closed');
          }
          if (mode == 'auth') {
            throw const AuthFailed(serverMessage: '[AUTHENTICATIONFAILED]');
          }
          return const <MessageHeader>[];
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          ReviewScreen(
            controller: controller,
            onOpenConnect: () {
              reconnectTapped += 1;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. No results state.
      await tester.tap(find.byKey(const Key('review_scan_inbox_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review_empty_no_results')), findsOneWidget);
      expect(find.text('No subscriptions or mail found'), findsOneWidget);

      // 2. Offline state.
      mode = 'offline';
      await tester.tap(find.byKey(const Key('review_scan_inbox_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review_error_offline')), findsOneWidget);
      expect(find.text('You appear to be offline'), findsOneWidget);

      // 3. Expired / rejected app password state with Reconnect action.
      mode = 'auth';
      await tester.tap(find.byKey(const Key('review_scan_inbox_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review_error_auth_failed')), findsOneWidget);
      expect(
        find.text('App password expired or rejected'),
        findsOneWidget,
      );
      final reconnectBtn = find.byKey(const Key('review_reconnect_button'));
      await tester.ensureVisible(reconnectBtn);
      await tester.tap(reconnectBtn);
      await tester.pumpAndSettle();
      expect(reconnectTapped, 1);
    });
  });
}
