import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';

Widget _wrapScreen(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      break;
    }
  }
  await tester.pumpAndSettle();
}

void main() {
  group('DebugAnalysisScreen', () {
    testWidgets(
        'runs Scan, persists aggregates, and never displays/stores subjects', (
      tester,
    ) async {
      final tempDir = await Directory.systemTemp.createTemp('inbox_debug_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final store = FileLocalDataStore(tempDir);
      final headers = <MessageHeader>[
        MessageHeader(
          uid: 1,
          fromAddress: '=?UTF-8?B?VGVjaCBOZXdz?= <digest@newsletter.example>',
          subject: 'SECRET_SUBJECT_NEVER_DISPLAYED_1',
          date: DateTime.utc(2026, 10),
          listId: '<weekly.newsletter.example>',
          listUnsubscribe: '<https://newsletter.example/oneclick>',
          listUnsubscribePost: 'List-Unsubscribe=One-Click',
        ),
        MessageHeader(
          uid: 2,
          fromAddress: 'deals@promo-shop.example',
          subject: 'SECRET_SUBJECT_NEVER_DISPLAYED_2',
          date: DateTime.utc(2026, 10, 5),
          precedence: 'bulk',
          listUnsubscribe: '<mailto:stop@promo-shop.example>',
        ),
        MessageHeader(
          uid: 3,
          fromAddress: 'alerts@finance-bank.example',
          subject: 'Your monthly invoice #88',
          date: DateTime.utc(2026, 10, 10),
        ),
      ];

      await tester.pumpWidget(
        _wrapScreen(
          DebugAnalysisScreen(
            aggregateStore: store,
            scanMailbox: () async => headers,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('debug_scan_button')));
      await _pumpUntilFound(
        tester,
        find.byKey(const Key('debug_noise_score')),
      );

      expect(find.byKey(const Key('debug_noise_score')), findsOneWidget);
      expect(find.textContaining('Noise Score:'), findsOneWidget);
      expect(find.text('newsletter.example'), findsOneWidget);
      expect(find.text('promo-shop.example'), findsOneWidget);
      expect(find.text('finance-bank.example'), findsOneWidget);
      expect(find.textContaining('Newsletters'), findsOneWidget);
      expect(find.textContaining('Promotions'), findsOneWidget);
      expect(find.textContaining('Finance'), findsOneWidget);
      expect(find.textContaining('one-click'), findsOneWidget);
      expect(find.textContaining('mailto'), findsOneWidget);
      expect(find.textContaining('none'), findsOneWidget);

      // Subjects must never appear anywhere in the debug UI or disk store.
      expect(
        find.textContaining('SECRET_SUBJECT_NEVER_DISPLAYED'),
        findsNothing,
      );
      expect(find.textContaining('invoice #88'), findsNothing);

      final rawJson = await tester.runAsync(
        () => File('${tempDir.path}/inbox_reset_state.json').readAsString(),
      );
      expect(rawJson, isNotNull);
      expect(
        rawJson!,
        isNot(contains('SECRET_SUBJECT_NEVER_DISPLAYED')),
      );
      expect(rawJson, isNot(contains('invoice #88')));
      expect(rawJson, contains('newsletter.example'));
    });

    testWidgets('loads previously saved aggregates without scanning', (
      tester,
    ) async {
      final tempDir = await Directory.systemTemp.createTemp('inbox_dbg_load_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final store = FileLocalDataStore(tempDir);
      await tester.runAsync(
        () => store.saveAll(<SenderAggregate>[
          SenderAggregate(
            senderAddress: 'news@saved-digest.example',
            senderDomain: 'saved-digest.example',
            senderKey: 'domain:saved-digest.example',
            messageCount: 14,
            firstReceivedAt: DateTime.utc(2026, 8),
            lastReceivedAt: DateTime.utc(2026, 10),
            emailsPerMonth: 7.0,
            hasListUnsubscribe: true,
            hasOneClickUnsubscribe: false,
            unsubscribeMethod: UnsubscribeMethod.https,
            category: SenderCategory.newsletters,
            categoryConfidence: 0.9,
          ),
        ]),
      );

      await tester.pumpWidget(
        _wrapScreen(
          DebugAnalysisScreen(aggregateStore: store),
        ),
      );
      await _pumpUntilFound(
        tester,
        find.byKey(const Key('debug_noise_score')),
      );

      expect(find.text('saved-digest.example'), findsOneWidget);
      expect(
        find.text('14 msgs • 7.0/mo • Newsletters • https'),
        findsOneWidget,
      );
    });

    testWidgets('AppShell opens DebugAnalysisScreen in debug builds', (
      tester,
    ) async {
      await tester.pumpWidget(InboxResetApp());
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      final debugBtn = find.byKey(const Key('debug_analysis_nav_button'));
      expect(debugBtn, findsOneWidget);

      await tester.tap(debugBtn);
      await tester.pumpAndSettle();

      expect(find.text('Debug Scan Inspector'), findsOneWidget);
      expect(find.byKey(const Key('debug_scan_button')), findsOneWidget);
    });
  });
}
