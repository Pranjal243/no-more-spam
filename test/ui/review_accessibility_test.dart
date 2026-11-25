import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Realistic mix of senders, including long names that stress wrapping.
List<MessageHeader> _headers() {
  final senders = <(String, String?, String?)>[
    (
      'The Extremely Long Weekly Technology Dispatch <digest@substack.com>',
      '<tech-dispatch.substack.com>',
      '<https://substack.com/unsub>',
    ),
    (
      'ShopDeals <deals@shopdeals.example>',
      null,
      '<mailto:stop@shopdeals.example>',
    ),
    ('Chase <alerts@chase.example>', null, null),
    (
      'Dev Weekly <news@devweekly.org>',
      '<issues.devweekly.org>',
      '<https://devweekly.org/unsub>',
    ),
  ];
  final headers = <MessageHeader>[];
  var uid = 1;
  for (final (from, listId, unsub) in senders) {
    for (var i = 0; i < 6; i++) {
      headers.add(
        MessageHeader(
          uid: uid++,
          fromAddress: from,
          subject: 'subject',
          date: DateTime.utc(2026, 9, 1 + i * 5),
          listId: listId,
          listUnsubscribe: unsub,
        ),
      );
    }
  }
  return headers;
}

Widget _wrap(Widget child, {required double textScale, required bool dark}) {
  return MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: app!,
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  const phone = Size(393, 852); // iPhone-class logical size.

  for (final stage in <ReviewFlowStage>[
    ReviewFlowStage.summary,
    ReviewFlowStage.dashboard,
  ]) {
    for (final dark in <bool>[false, true]) {
      for (final textScale in <double>[1.0, 1.5, 2.0]) {
        final theme = dark ? 'dark' : 'light';
        testWidgets(
            '${stage.name} on a phone, $theme theme, ${textScale}x text: '
            'no overflow, WCAG AA contrast, 48dp labelled tap targets',
            (tester) async {
          final semantics = tester.ensureSemantics();
          tester.view.physicalSize = phone * 3;
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);

          final result = await const InboxAnalysisEngine(useIsolate: false)
              .analyze(_headers());
          final controller = ReviewDashboardController(
            initialResult: result,
            initialStage: stage,
            initialHasCredentials: true,
          );
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            _wrap(
              ReviewScreen(controller: controller),
              textScale: textScale,
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'layout overflow');
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          semantics.dispose();
        });
      }
    }
  }

  testWidgets(
      'on a phone the first sender starts above the sticky bar, and the '
      'keep-favourites card is per category', (tester) async {
    tester.view.physicalSize = phone * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final result =
        await const InboxAnalysisEngine(useIsolate: false).analyze(_headers());
    final controller = ReviewDashboardController(
      initialResult: result,
      initialStage: ReviewFlowStage.dashboard,
      initialHasCredentials: true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(ReviewScreen(controller: controller), textScale: 1, dark: false),
    );
    await tester.pumpAndSettle();

    // Sender cards are keyed by their senderKey.
    final senderCard = find.byKey(
      ValueKey<String>(controller.filteredSenders.first.senderKey),
    );
    final stickyTop =
        tester.getRect(find.byKey(const Key('review_sticky_action_bar'))).top;
    expect(tester.getRect(senderCard).top, lessThan(stickyTop));

    // All tab: a hint instead of a bulk-select across every category.
    expect(find.byKey(const Key('review_keep_prompt_hint')), findsOneWidget);
    expect(
      find.byKey(const Key('review_bulk_select_rest_button')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('category_tab_newsletters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review_keep_prompt_card')), findsOneWidget);
    expect(find.byKey(const Key('review_keep_prompt_hint')), findsNothing);
  });

  testWidgets('at 200% text the metric tiles stack instead of breaking words',
      (tester) async {
    tester.view.physicalSize = phone * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final result =
        await const InboxAnalysisEngine(useIsolate: false).analyze(_headers());
    final controller = ReviewDashboardController(
      initialResult: result,
      initialStage: ReviewFlowStage.dashboard,
      initialHasCredentials: true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrap(ReviewScreen(controller: controller), textScale: 2, dark: false),
    );
    await tester.pumpAndSettle();

    final noise = tester.getRect(find.text('Noise Score'));
    final senders = tester.getRect(find.text('Senders found'));
    expect(senders.top, greaterThan(noise.bottom), reason: 'stacked');
    expect(senders.left, noise.left);
  });
}
