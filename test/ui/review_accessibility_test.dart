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
}
