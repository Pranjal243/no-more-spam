import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_local_data_store.dart';

List<MessageHeader> _headers() => <MessageHeader>[
      for (var i = 0; i < 3; i++)
        MessageHeader(
          uid: i + 1,
          fromAddress: 'Weekly Digest <news@digest.example>',
          date: DateTime.utc(2026, 11, 1 + i),
          listId: '<weekly.digest.example>',
          listUnsubscribe: '<https://digest.example/u>',
        ),
    ];

Future<ReviewDashboardController> _scan(
  WidgetTester tester,
  SenderAggregateStore store,
) async {
  final controller = ReviewDashboardController(
    aggregateStore: store,
    syncStateRepository: store as SyncStateRepository,
    analysisEngine: const InboxAnalysisEngine(useIsolate: false),
    scanMailbox: () async => _headers(),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: ReviewScreen(controller: controller)),
    ),
  );
  await controller.scanInbox();
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('memory-only storage: results for the session plus a notice',
      (tester) async {
    final store = MemoryOnlyLocalDataStore();
    final controller = await _scan(tester, store);

    expect(controller.isMemoryOnlyStorage, isTrue);
    expect(find.byKey(const Key('review_memory_only_notice')), findsOneWidget);
    expect(
      find.text(
        'Set a device passcode so results can be saved between launches.',
      ),
      findsOneWidget,
    );
    expect(find.text('Your Inbox Snapshot'), findsOneWidget);
    expect(await store.loadAll(), hasLength(1), reason: 'kept in memory');
  });

  testWidgets('protected storage: no notice', (tester) async {
    final controller = await _scan(tester, InMemoryLocalDataStore());
    expect(controller.isMemoryOnlyStorage, isFalse);
    expect(find.byKey(const Key('review_memory_only_notice')), findsNothing);
  });
}
