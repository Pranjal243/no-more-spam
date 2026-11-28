import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_guide_assets.dart';

final class _RecordingOpener implements LinkOpener {
  final List<Uri> opened = <Uri>[];
  @override
  Future<bool> openInAppBrowser(Uri url) async {
    opened.add(url);
    return true;
  }
}

Future<_RecordingOpener> _pumpPanel(
  WidgetTester tester, {
  String? senderDomain,
}) async {
  tester.view.physicalSize = const Size(393, 1400) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final opener = _RecordingOpener();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: DeleteAccountPanel(
          repository: testDeletionGuideRepository(),
          linkOpener: opener,
          senderDomain: senderDomain,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return opener;
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a verified guide: steps, warnings, official page, report link',
      (tester) async {
    final opener =
        await _pumpPanel(tester, senderDomain: 'mail.streamflix.com');

    expect(find.text('Delete your StreamFlix account'), findsOneWidget);
    expect(find.byKey(const Key('deletion_unverified_label')), findsNothing);
    expect(find.text('Difficulty: Easy'), findsOneWidget);
    expect(find.text('You can cancel within 30 days.'), findsOneWidget);
    expect(find.byKey(const Key('deletion_step_3')), findsOneWidget);
    expect(find.text('Last verified Nov 20, 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('deletion_open_official')));
    await tester.pump();
    expect(
      opener.opened.single.toString(),
      'https://help.streamflix.com/delete-account',
    );

    await _scrollTo(tester, find.byKey(const Key('deletion_report_outdated')));
    await tester.tap(find.byKey(const Key('deletion_report_outdated')));
    await tester.pump();
    final issue = opener.opened.last;
    expect(issue.host, 'github.com');
    expect(issue.queryParameters['title'], contains('streamflix'));
  });

  testWidgets('an unverified guide shows a visible Not yet verified label',
      (tester) async {
    await _pumpPanel(tester, senderDomain: 'news.shopnow.co.uk');

    expect(find.text('Delete your ShopNow account'), findsOneWidget);
    expect(find.byKey(const Key('deletion_unverified_label')), findsOneWidget);
    expect(find.text('Not yet verified'), findsOneWidget);
    expect(find.text('Difficulty: Contact support'), findsOneWidget);
    expect(find.byKey(const Key('deletion_open_official')), findsNothing);
    expect(find.textContaining('Drafted'), findsOneWidget);
    // Contact support guides include the erasure request.
    expect(find.byKey(const Key('deletion_template')), findsOneWidget);
  });

  testWidgets('a look-alike domain gets the fallback, not the guide',
      (tester) async {
    await _pumpPanel(tester, senderDomain: 'streamflix.com.evil.example');
    expect(find.text('Delete your StreamFlix account'), findsNothing);
    expect(find.text('No guide for evil.example yet'), findsOneWidget);
  });

  testWidgets(
      'unknown platform: general steps, copyable template, domain-only '
      'suggestion', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final opener =
        await _pumpPanel(tester, senderDomain: 'deals.gizmo.example');

    expect(find.byKey(const Key('deletion_fallback')), findsOneWidget);
    expect(find.text('No guide for gizmo.example yet'), findsOneWidget);
    expect(find.byKey(const Key('deletion_generic_step_4')), findsOneWidget);
    expect(find.textContaining('Article 17'), findsOneWidget);
    expect(
      find.textContaining('Digital Personal Data Protection Act'),
      findsOneWidget,
    );

    await _scrollTo(tester, find.byKey(const Key('deletion_copy_template')));
    await tester.tap(find.byKey(const Key('deletion_copy_template')));
    await tester.pumpAndSettle();
    expect(copied, startsWith('Subject: Request to delete my personal data'));
    expect(copied, contains('Hello gizmo.example team'));
    expect(copied, contains('[your email address]'));
    expect(copied, isNot(contains('@')), reason: 'no address is filled in');
    expect(find.text('Copied. Paste it into a new email.'), findsOneWidget);

    await _scrollTo(tester, find.byKey(const Key('deletion_suggest_guide')));
    await tester.tap(find.byKey(const Key('deletion_suggest_guide')));
    await tester.pump();
    final issue = opener.opened.single;
    expect(issue.host, 'github.com');
    expect(issue.path, endsWith('/issues/new'));
    final text = issue.queryParameters.values.join(' ');
    expect(text, contains('gizmo.example'));
    expect(text, isNot(contains('deals.gizmo.example')));
    expect(text, isNot(contains('@')));
  });

  testWidgets('no sender: guide list, open a guide, back to the list',
      (tester) async {
    await _pumpPanel(tester);

    expect(find.text('Delete an account'), findsOneWidget);
    expect(find.byKey(const Key('deletion_list_streamflix')), findsOneWidget);
    expect(find.text('Contact support · Not yet verified'), findsOneWidget);

    await tester.tap(find.byKey(const Key('deletion_list_streamflix')));
    await tester.pumpAndSettle();
    expect(find.text('Delete your StreamFlix account'), findsOneWidget);

    await tester.tap(find.text('All guides'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('deletion_list_shopnow')), findsOneWidget);
  });

  test('feedback links never carry an address or anything but a domain', () {
    expect(GuideFeedbackLinks.suggestGuide('someone@gizmo.example'), isNull);
    expect(GuideFeedbackLinks.suggestGuide('Gizmo Shop <x@y.example>'), isNull);
    expect(GuideFeedbackLinks.suggestGuide('gizmo.example'), isNotNull);
  });
}
