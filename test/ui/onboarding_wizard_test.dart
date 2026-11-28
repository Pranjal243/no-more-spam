import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

final class _RecordingLinkOpener implements LinkOpener {
  final List<Uri> openedUrls = <Uri>[];
  bool shouldSucceed = true;

  @override
  Future<bool> openInAppBrowser(Uri url) async {
    openedUrls.add(url);
    return shouldSucceed;
  }
}

final class _FakeConnectionTester implements MailboxConnectionTester {
  Object? errorToThrow;
  ProviderGuide? lastGuide;
  String? lastEmail;
  String? lastPassword;

  @override
  Future<void> testAndSave({
    required ProviderGuide guide,
    required String email,
    required String appPassword,
  }) async {
    lastGuide = guide;
    lastEmail = email;
    lastPassword = appPassword;
    final err = errorToThrow;
    if (err != null) {
      throw err;
    }
  }
}

final class _FakeCredentialStore implements CredentialStore {
  @override
  Future<bool> hasAny() async => false;

  bool cleared = false;

  @override
  Future<void> clearAll() async {
    cleared = true;
  }

  @override
  Future<void> delete(String providerId) async {}

  @override
  Future<ProviderCredentials?> read(String providerId) async => null;

  @override
  Future<void> write(
    String providerId,
    ProviderCredentials credentials,
  ) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? simulatedClipboard;

  setUp(() {
    simulatedClipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      SystemChannels.platform,
      (methodCall) async {
        if (methodCall.method == 'Clipboard.getData') {
          if (simulatedClipboard == null) {
            return null;
          }
          return <String, dynamic>{'text': simulatedClipboard};
        }
        if (methodCall.method == 'Clipboard.setData') {
          final args = methodCall.arguments as Map<Object?, Object?>;
          simulatedClipboard = args['text'] as String?;
          return null;
        }
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  var shellInstanceId = 0;

  Widget buildApp({
    required InMemoryWizardProgressStore progressStore,
    required _RecordingLinkOpener linkOpener,
    required _FakeConnectionTester connectionTester,
    OnboardingSessionController? sessionController,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    shellInstanceId += 1;
    return MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AppShell(
        key: ValueKey<int>(shellInstanceId),
        guideRepository: GuideRepository(),
        progressStore: progressStore,
        linkOpener: linkOpener,
        connectionTester: connectionTester,
        sessionController: sessionController,
      ),
    );
  }

  Future<void> pumpUntilLoaded(WidgetTester tester) async {
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50; i++) {
      if (finder.evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  group('Step 3 Setup Wizard UI', () {
    testWidgets('every bundled guide renders every step end-to-end', (
      tester,
    ) async {
      final catalog = (await tester.runAsync(
        () => GuideRepository().loadBundled(),
      ))!;

      for (final guide in catalog.providers) {
        final progressStore = InMemoryWizardProgressStore();
        final linkOpener = _RecordingLinkOpener();
        final connectionTester = _FakeConnectionTester();

        await tester.pumpWidget(
          buildApp(
            progressStore: progressStore,
            linkOpener: linkOpener,
            connectionTester: connectionTester,
          ),
        );
        await pumpUntilLoaded(tester);

        await tester.ensureVisible(
          find.byKey(Key('provider_tile_${guide.id}')),
        );
        await tester.tap(find.byKey(Key('provider_tile_${guide.id}')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('start_setup_button')));
        await tester.tap(find.byKey(const Key('start_setup_button')));
        await tester.pumpAndSettle();

        for (var i = 0; i < guide.steps.length; i++) {
          final step = guide.steps[i];
          expect(
            find.text('Step ${i + 1} of ${guide.steps.length}'),
            findsOneWidget,
          );
          expect(find.text(step.title), findsOneWidget);
          expect(find.text(step.body), findsOneWidget);

          if (step.type == GuideStepType.openUrl) {
            await tester.ensureVisible(
              find.byKey(const Key('wizard_open_url_button')),
            );
            await tester.tap(find.byKey(const Key('wizard_open_url_button')));
            await tester.pumpAndSettle();
            expect(linkOpener.openedUrls, contains(step.url));
          } else if (step.type == GuideStepType.troubleshoot) {
            await tester.ensureVisible(
              find.byKey(const Key('wizard_troubleshoot_item_0')),
            );
            await tester.tap(
              find.byKey(const Key('wizard_troubleshoot_item_0')),
            );
            await tester.pumpAndSettle();
            expect(
              find.text(step.troubleshootItems.first.answer),
              findsOneWidget,
            );
          }

          if (i < guide.steps.length - 1) {
            await tester.tap(find.byKey(const Key('wizard_done_next_button')));
            await tester.pumpAndSettle();
          }
        }

        // Back navigates cleanly down to step 1 and back to provider tiles.
        for (var i = guide.steps.length - 1; i >= 0; i--) {
          await tester.tap(find.byKey(const Key('wizard_back_button')));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.byKey(const Key('start_setup_button')));
        expect(find.byKey(const Key('start_setup_button')), findsOneWidget);
      }
    });

    testWidgets(
        'auto-detects domain, keeps coming-soon disabled, opens bottom sheet',
        (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        final progressStore = InMemoryWizardProgressStore();
        final linkOpener = _RecordingLinkOpener();
        final connectionTester = _FakeConnectionTester();

        await tester.pumpWidget(
          buildApp(
            progressStore: progressStore,
            linkOpener: linkOpener,
            connectionTester: connectionTester,
          ),
        );
        await pumpUntilLoaded(tester);

        await tester.enterText(
          find.byKey(const Key('provider_email_field')),
          'alice@googlemail.com',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Detected Gmail from your email domain.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('provider_email_field')),
          'bob@yahoo.co.uk',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Detected Yahoo Mail from your email domain.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('provider_email_field')),
          'carol@me.com',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Detected iCloud Mail from your email domain.'),
          findsOneWidget,
        );

        final comingSoonFinder = find.byKey(
          const Key('provider_tile_coming_soon'),
        );
        await tester.ensureVisible(comingSoonFinder);
        await tester.pumpAndSettle();
        final node = tester.getSemantics(comingSoonFinder);
        final data = node.getSemanticsData();
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);

        await tester.ensureVisible(
          find.byKey(const Key('why_need_this_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('why_need_this_button')));
        await tester.pumpAndSettle();
        expect(find.text('Why use an app password?'), findsOneWidget);
        expect(find.text('Got it'), findsOneWidget);
        final closeSheetFinder = find.byKey(
          const Key('why_sheet_close_button'),
        );
        await tester.ensureVisible(closeSheetFinder);
        await tester.pumpAndSettle();
        await tester.tap(closeSheetFinder);
        await tester.pumpAndSettle();
        expect(find.text('Why use an app password?'), findsNothing);
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets(
        'pastes app password stripping spaces but keeping dashes, offers '
        'clipboard clear, and connects', (tester) async {
      simulatedClipboard = '  abcd-efgh ijkl\nmnop  ';
      final progressStore = InMemoryWizardProgressStore(
        initial: const WizardProgress(guideId: 'icloud_imap', stepIndex: 3),
      );
      final linkOpener = _RecordingLinkOpener();
      final connectionTester = _FakeConnectionTester();

      await tester.pumpWidget(
        buildApp(
          progressStore: progressStore,
          linkOpener: linkOpener,
          connectionTester: connectionTester,
        ),
      );
      await pumpUntilLoaded(tester);

      await tester.ensureVisible(
        find.byKey(const Key('wizard_input_email_field')),
      );
      await tester.enterText(
        find.byKey(const Key('wizard_input_email_field')),
        'alice@icloud.com',
      );
      await tester.ensureVisible(find.byKey(const Key('wizard_paste_button')));
      await tester.tap(find.byKey(const Key('wizard_paste_button')));
      await tester.pumpAndSettle();

      final passwordField = tester.widget<TextField>(
        find.byKey(const Key('wizard_input_password_field')),
      );
      expect(passwordField.obscureText, isTrue);
      expect(passwordField.controller!.text, 'abcd-efghijklmnop');

      simulatedClipboard = 'abcd - efgh - ijkl - mnop';
      await tester.ensureVisible(find.byKey(const Key('wizard_paste_button')));
      await tester.tap(find.byKey(const Key('wizard_paste_button')));
      await tester.pumpAndSettle();
      expect(passwordField.controller!.text, 'abcd-efgh-ijkl-mnop');

      expect(
        find.byKey(const Key('wizard_clear_clipboard_banner')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('wizard_clear_clipboard_button')),
      );
      await tester.tap(find.byKey(const Key('wizard_clear_clipboard_button')));
      await tester.pumpAndSettle();
      expect(simulatedClipboard, '');
      expect(find.text('Clipboard cleared.'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('wizard_toggle_password_visibility')),
      );
      await tester.tap(
        find.byKey(const Key('wizard_toggle_password_visibility')),
      );
      await tester.pumpAndSettle();
      final toggledField = tester.widget<TextField>(
        find.byKey(const Key('wizard_input_password_field')),
      );
      expect(toggledField.obscureText, isFalse);

      await tester.ensureVisible(
        find.byKey(const Key('wizard_test_connection_button')),
      );
      await tester.tap(find.byKey(const Key('wizard_test_connection_button')));
      await tester.pumpAndSettle();

      expect(connectionTester.lastEmail, 'alice@icloud.com');
      expect(connectionTester.lastPassword, 'abcd-efgh-ijkl-mnop');
      expect(find.byKey(const Key('wizard_success_banner')), findsOneWidget);
      expect(find.text('Connected to iCloud Mail'), findsOneWidget);
    });

    testWidgets('maps typed IMAP exceptions to friendly localized messages', (
      tester,
    ) async {
      final catalog = (await tester.runAsync(
        () => GuideRepository().loadBundled(),
      ))!;
      final gmail = catalog.byId('gmail_imap')!;
      final icloud = catalog.byId('icloud_imap')!;

      Future<void> pumpErrorScenario(
        ProviderGuide guide,
        Object error,
        String expectedSubstring,
      ) async {
        final progressStore = InMemoryWizardProgressStore(
          initial: WizardProgress(
            guideId: guide.id,
            stepIndex: guide.steps.length - 1,
          ),
        );
        final connectionTester = _FakeConnectionTester()..errorToThrow = error;
        await tester.pumpWidget(
          buildApp(
            progressStore: progressStore,
            linkOpener: _RecordingLinkOpener(),
            connectionTester: connectionTester,
          ),
        );
        await pumpUntilLoaded(tester);

        await tester.ensureVisible(
          find.byKey(const Key('wizard_input_email_field')),
        );
        await tester.enterText(
          find.byKey(const Key('wizard_input_email_field')),
          'user@example.com',
        );
        await tester.ensureVisible(
          find.byKey(const Key('wizard_input_password_field')),
        );
        await tester.enterText(
          find.byKey(const Key('wizard_input_password_field')),
          'abcd-efgh-ijkl-mnop',
        );
        await tester.ensureVisible(
          find.byKey(const Key('wizard_test_connection_button')),
        );
        await tester.tap(
          find.byKey(const Key('wizard_test_connection_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('wizard_error_banner')), findsOneWidget);
        expect(find.textContaining(expectedSubstring), findsOneWidget);
      }

      await pumpErrorScenario(
        gmail,
        const AuthFailed(serverMessage: '[AUTHENTICATIONFAILED]'),
        'Sign-in was rejected. Check that the email address is spelled '
        'correctly, that you pasted the newly generated app password (not your '
        'main account password), and that 2-Step Verification is on.',
      );
      await pumpErrorScenario(
        icloud,
        const AuthFailed(serverMessage: '[AUTHENTICATIONFAILED]'),
        'trying both your iCloud username and full address',
      );
      await pumpErrorScenario(
        gmail,
        const NetworkError('Socket error'),
        'Could not reach imap.gmail.com',
      );
      await pumpErrorScenario(
        gmail,
        const TimeoutError('Timed out', duration: Duration(seconds: 5)),
        'took too long to respond',
      );
      await pumpErrorScenario(
        gmail,
        const TlsError('TLS fail'),
        'secure encrypted connection',
      );
      await pumpErrorScenario(
        gmail,
        const ServerRejected(serverMessage: 'NO'),
        'refused read-only mailbox access',
      );
      await pumpErrorScenario(
        gmail,
        const ProviderConnectionException('No host'),
        'Missing mail server configuration',
      );
    });

    testWidgets(
        'shows read-only Signing in as line on final step and Edit opens '
        'and focuses email field', (tester) async {
      final progressStore = InMemoryWizardProgressStore();
      final linkOpener = _RecordingLinkOpener();
      final connectionTester = _FakeConnectionTester();

      await tester.pumpWidget(
        buildApp(
          progressStore: progressStore,
          linkOpener: linkOpener,
          connectionTester: connectionTester,
        ),
      );
      await pumpUntilLoaded(tester);

      await tester.enterText(
        find.byKey(const Key('provider_email_field')),
        'name@gmail.com',
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('start_setup_button')));
      await tester.tap(find.byKey(const Key('start_setup_button')));
      await tester.pumpAndSettle();

      // Walk to the final step (Gmail has 4 steps).
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('wizard_done_next_button')));
        await tester.pumpAndSettle();
      }

      expect(
        find.byKey(const Key('wizard_signing_in_as_row')),
        findsOneWidget,
      );
      expect(find.text('Signing in as name@gmail.com'), findsOneWidget);
      expect(find.byKey(const Key('wizard_input_email_field')), findsNothing);

      final signingAsOffset = tester.getTopLeft(
        find.byKey(const Key('wizard_signing_in_as_row')),
      );
      final passwordOffset = tester.getTopLeft(
        find.byKey(const Key('wizard_input_password_field')),
      );
      expect(signingAsOffset.dy, lessThan(passwordOffset.dy));

      await tester.tap(find.byKey(const Key('wizard_edit_email_button')));
      await tester.pumpAndSettle();

      final emailFieldFinder = find.byKey(
        const Key('wizard_input_email_field'),
      );
      expect(emailFieldFinder, findsOneWidget);
      final emailField = tester.widget<TextField>(emailFieldFinder);
      expect(emailField.controller!.text, 'name@gmail.com');
      expect(emailField.focusNode!.hasFocus, isTrue);

      await tester.enterText(emailFieldFinder, 'fixed@gmail.com');
      await tester.enterText(
        find.byKey(const Key('wizard_input_password_field')),
        'abcd efgh ijkl mnop',
      );
      await tester.ensureVisible(
        find.byKey(const Key('wizard_test_connection_button')),
      );
      await tester.tap(find.byKey(const Key('wizard_test_connection_button')));
      await tester.pumpAndSettle();

      expect(connectionTester.lastEmail, 'fixed@gmail.com');
      expect(find.byKey(const Key('wizard_success_banner')), findsOneWidget);
    });

    testWidgets(
        'validates email format on entry and shows non-blocking provider '
        'domain mismatch hint', (tester) async {
      final progressStore = InMemoryWizardProgressStore();
      final linkOpener = _RecordingLinkOpener();
      final connectionTester = _FakeConnectionTester();

      await tester.pumpWidget(
        buildApp(
          progressStore: progressStore,
          linkOpener: linkOpener,
          connectionTester: connectionTester,
        ),
      );
      await pumpUntilLoaded(tester);

      // Invalid format shows inline error on entry without crashing.
      await tester.enterText(
        find.byKey(const Key('provider_email_field')),
        'not-an-email',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Enter a valid email address (for example, name@example.com).',
        ),
        findsOneWidget,
      );

      // Mismatched domain against chosen provider shows gentle hint on Connect.
      await tester.enterText(
        find.byKey(const Key('provider_email_field')),
        'person@yahoo.com',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('provider_tile_gmail_imap')),
      );
      await tester.tap(find.byKey(const Key('provider_tile_gmail_imap')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('provider_email_domain_hint')),
        findsOneWidget,
      );
      expect(
        find.text('This doesn\'t look like a Gmail address. Is that right?'),
        findsOneWidget,
      );

      // Does not block starting the Gmail guide.
      await tester.ensureVisible(find.byKey(const Key('start_setup_button')));
      await tester.tap(find.byKey(const Key('start_setup_button')));
      await tester.pumpAndSettle();

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('wizard_done_next_button')));
        await tester.pumpAndSettle();
      }

      // Mismatch hint also shows on the final step and allows editing/testing.
      expect(find.text('Signing in as person@yahoo.com'), findsOneWidget);
      expect(find.byKey(const Key('wizard_email_domain_hint')), findsOneWidget);
      expect(
        find.text('This doesn\'t look like a Gmail address. Is that right?'),
        findsOneWidget,
      );

      // Editing email to malformed text validates on entry on the final step.
      await tester.tap(find.byKey(const Key('wizard_edit_email_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('wizard_input_email_field')),
        'person@gmail',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Enter a valid email address (for example, name@example.com).',
        ),
        findsOneWidget,
      );

      // Entering valid custom domain keeps gentle hint but does not block.
      await tester.enterText(
        find.byKey(const Key('wizard_input_email_field')),
        'person@company.com',
      );
      await tester.pumpAndSettle();
      expect(
        find.text('This doesn\'t look like a Gmail address. Is that right?'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('wizard_input_password_field')),
        'abcd-efgh-ijkl-mnop',
      );
      await tester.ensureVisible(
        find.byKey(const Key('wizard_test_connection_button')),
      );
      await tester.tap(find.byKey(const Key('wizard_test_connection_button')));
      await tester.pumpAndSettle();

      expect(connectionTester.lastEmail, 'person@company.com');
      expect(find.byKey(const Key('wizard_success_banner')), findsOneWidget);
    });

    testWidgets(
        'shows exact AuthFailed guidance checking email spelling, new app '
        'password, and 2-Step Verification', (tester) async {
      final progressStore = InMemoryWizardProgressStore(
        initial: const WizardProgress(guideId: 'gmail_imap', stepIndex: 3),
      );
      final connectionTester = _FakeConnectionTester();
      connectionTester.errorToThrow = const AuthFailed(
        serverMessage: '[AUTHENTICATIONFAILED]',
      );

      await tester.pumpWidget(
        buildApp(
          progressStore: progressStore,
          linkOpener: _RecordingLinkOpener(),
          connectionTester: connectionTester,
        ),
      );
      await pumpUntilLoaded(tester);

      await tester.enterText(
        find.byKey(const Key('wizard_input_email_field')),
        'typo@gmail.com',
      );
      await tester.enterText(
        find.byKey(const Key('wizard_input_password_field')),
        'wrong-pass',
      );
      await tester.ensureVisible(
        find.byKey(const Key('wizard_test_connection_button')),
      );
      await tester.tap(find.byKey(const Key('wizard_test_connection_button')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Sign-in was rejected. Check that the email address is spelled '
          'correctly, that you pasted the newly generated app password (not '
          'your main account password), and that 2-Step Verification is on.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('restores saved guideId and stepIndex across rebuilds', (
      tester,
    ) async {
      final progressStore = InMemoryWizardProgressStore(
        initial: const WizardProgress(guideId: 'yahoo_imap', stepIndex: 2),
      );

      await tester.pumpWidget(
        buildApp(
          progressStore: progressStore,
          linkOpener: _RecordingLinkOpener(),
          connectionTester: _FakeConnectionTester(),
          themeMode: ThemeMode.dark,
        ),
      );
      await pumpUntilLoaded(tester);

      expect(find.text('Step 3 of 4'), findsOneWidget);
      expect(find.text('Yahoo app password tips'), findsOneWidget);
    });

    testWidgets('FinishCleanupTile opens revoke link and wipes local data', (
      tester,
    ) async {
      final credStore = _FakeCredentialStore();
      final progressStore = InMemoryWizardProgressStore(
        initial: const WizardProgress(guideId: 'gmail_imap', stepIndex: 1),
      );
      final session = OnboardingSessionController(
        credentialStore: credStore,
        progressStore: progressStore,
      );
      final linkOpener = _RecordingLinkOpener();

      await tester.pumpWidget(
        buildApp(
          progressStore: progressStore,
          linkOpener: linkOpener,
          connectionTester: _FakeConnectionTester(),
          sessionController: session,
        ),
      );
      await pumpUntilLoaded(tester);

      await tester.tap(find.text('Finish'));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('finish_open_revoke_link_button')),
      );

      await tester.ensureVisible(
        find.byKey(const Key('finish_open_revoke_link_button')),
      );
      await tester.tap(find.byKey(const Key('finish_open_revoke_link_button')));
      await tester.pumpAndSettle();
      expect(
        linkOpener.openedUrls,
        contains(Uri.parse('https://myaccount.google.com/apppasswords')),
      );

      await tester.ensureVisible(
        find.byKey(const Key('finish_wipe_local_data_button')),
      );
      await tester.tap(find.byKey(const Key('finish_wipe_local_data_button')));
      await tester.pumpAndSettle();
      // Nothing is wiped until the user confirms.
      expect(credStore.cleared, isFalse);
      await tester.tap(find.byKey(const Key('wipe_confirm_dialog_confirm')));
      await tester.pumpAndSettle();

      expect(credStore.cleared, isTrue);
      expect(await progressStore.load(), isNull);
    });
  });
}
