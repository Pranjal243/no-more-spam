// Widget tests: in-memory fakes only, no real file I/O.
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_local_data_store.dart';
import '../helpers/memory_credentials.dart';

SenderAggregate _sender(
  String domain, {
  UnsubscribeStatus status = UnsubscribeStatus.none,
  DateTime? guideOpenedAt,
}) =>
    SenderAggregate(
      senderAddress: 'news@$domain',
      displayName: 'Sender $domain',
      senderKey: 'domain:$domain',
      senderDomain: domain,
      messageCount: 3,
      lastReceivedAt: DateTime.utc(2026, 11, 20),
      hasListUnsubscribe: true,
      hasOneClickUnsubscribe: false,
      unsubscribe: status == UnsubscribeStatus.none
          ? UnsubscribeRecord.none
          : UnsubscribeRecord(status: status),
      deletionGuideOpenedAt: guideOpenedAt,
    );

final class _Fixture {
  _Fixture() {
    credentials = SecureCredentialStore(backend: keychain);
    session = OnboardingSessionController(
      credentialStore: credentials,
      syncStateRepository: data,
      aggregateStore: data,
      progressStore: progress,
    );
    inspector = StoredDataInspector(
      credentialStore: credentials,
      aggregateStore: data,
      syncStateRepository: data,
    );
  }

  final MemorySecureStorageBackend keychain = MemorySecureStorageBackend();
  late final SecureCredentialStore credentials;
  final InMemoryLocalDataStore data = InMemoryLocalDataStore();
  final InMemoryWizardProgressStore progress = InMemoryWizardProgressStore(
    initial: const WizardProgress(guideId: 'gmail_imap', stepIndex: 2),
  );
  late final OnboardingSessionController session;
  late final StoredDataInspector inspector;

  Future<void> seed() async {
    await credentials.write('gmail_imap', fakeCredentials);
    await data.saveAll(<SenderAggregate>[
      _sender('a.example', status: UnsubscribeStatus.requested),
      _sender('b.example', status: UnsubscribeStatus.stillReceiving),
      _sender('c.example', guideOpenedAt: DateTime.utc(2026, 11, 3)),
    ]);
    await data.save(
      SyncState(
        providerId: 'gmail_imap',
        folder: 'INBOX',
        uidValidity: 1,
        lastSyncedUid: 9,
        lastSyncedAt: DateTime.utc(2026, 11, 27, 18),
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  bool waitForAssets = false,
}) async {
  tester.view.physicalSize = const Size(393, 1600) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
  if (waitForAssets) {
    // Bundled guide assets load outside the fake-async zone.
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pump(const Duration(milliseconds: 500));
    return;
  }
  await tester.pumpAndSettle();
}

String _value(WidgetTester tester, String rowKey) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(Key(rowKey)),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data)
      .toList();
  return texts.last!;
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('Settings', () {
    testWidgets('stored-data panel reflects the real stores', (tester) async {
      final f = _Fixture();
      await f.seed();
      await _pump(
        tester,
        SettingsScreen(sessionController: f.session, inspector: f.inspector),
      );

      expect(
        _value(tester, 'stored_data_credentials'),
        l10n.storedDataCredentialsYes,
      );
      expect(_value(tester, 'stored_data_senders'), '3');
      expect(_value(tester, 'stored_data_last_scan'), contains('2026'));
      expect(_value(tester, 'stored_data_protection'), l10n.storedDataUnknown);
      // No user accounts, so no Delete account entry.
      expect(find.textContaining('Delete account'), findsNothing);
    });

    testWidgets('memory-only mode is shown', (tester) async {
      final memory = MemoryOnlyLocalDataStore();
      final credentials =
          SecureCredentialStore(backend: MemorySecureStorageBackend());
      await _pump(
        tester,
        SettingsScreen(
          sessionController: OnboardingSessionController(
            credentialStore: credentials,
            syncStateRepository: memory,
            aggregateStore: memory,
            progressStore: InMemoryWizardProgressStore(),
          ),
          inspector: StoredDataInspector(
            credentialStore: credentials,
            aggregateStore: memory,
            syncStateRepository: memory,
          ),
        ),
      );
      expect(
        _value(tester, 'stored_data_protection'),
        l10n.storedDataMemoryOnly,
      );
      expect(_value(tester, 'stored_data_last_scan'), l10n.storedDataNever);
      expect(
        _value(tester, 'stored_data_credentials'),
        l10n.storedDataCredentialsNo,
      );
    });

    testWidgets('disconnect asks first and removes credentials only',
        (tester) async {
      final f = _Fixture();
      await f.seed();
      await _pump(
        tester,
        SettingsScreen(sessionController: f.session, inspector: f.inspector),
      );

      await tester.tap(find.byKey(const Key('settings_disconnect')));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const Key('disconnect_confirm_dialog_cancel')));
      await tester.pumpAndSettle();
      expect(await f.credentials.hasAny(), isTrue);

      await tester.tap(find.byKey(const Key('settings_disconnect')));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const Key('disconnect_confirm_dialog_confirm')));
      await tester.pumpAndSettle();

      expect(await f.credentials.hasAny(), isFalse);
      expect(await f.data.loadAll(), hasLength(3));
      expect(await f.progress.load(), isNotNull);
      expect(find.text(l10n.disconnectDoneMessage), findsOneWidget);
      expect(
        _value(tester, 'stored_data_credentials'),
        l10n.storedDataCredentialsNo,
      );
      expect(_value(tester, 'stored_data_senders'), '3');
    });

    testWidgets('wipe asks first, then removes everything', (tester) async {
      final f = _Fixture();
      await f.seed();
      await _pump(
        tester,
        SettingsScreen(sessionController: f.session, inspector: f.inspector),
      );

      await tester.tap(find.byKey(const Key('settings_wipe')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.wipeConfirmBody), findsOneWidget);
      await tester.tap(find.byKey(const Key('wipe_confirm_dialog_cancel')));
      await tester.pumpAndSettle();
      expect(await f.data.loadAll(), hasLength(3));

      await tester.tap(find.byKey(const Key('settings_wipe')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('wipe_confirm_dialog_confirm')));
      await tester.pumpAndSettle();

      expect(f.keychain.values, isEmpty);
      expect(await f.data.loadAll(), isEmpty);
      expect(await f.data.lastSyncedAt(), isNull);
      expect(await f.progress.load(), isNull);
      expect(_value(tester, 'stored_data_senders'), '0');
      expect(find.text(l10n.finishWipeSuccessMessage), findsOneWidget);
    });

    testWidgets('privacy, about and licenses', (tester) async {
      final f = _Fixture();
      await _pump(
        tester,
        SettingsScreen(sessionController: f.session, inspector: f.inspector),
      );

      expect(
        find.text(
          l10n.settingsVersion(AppConfig.versionName, AppConfig.buildNumber),
        ),
        findsOneWidget,
      );
      expect(
        find.text(l10n.settingsAboutTitle(AppConfig.appName)),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('settings_licenses')));
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_privacy')));
      await tester.pumpAndSettle();
      expect(find.byType(PrivacyScreen), findsOneWidget);
      expect(find.text(l10n.privacyNoAccounts), findsOneWidget);
      expect(find.byKey(const Key('stored_data_panel')), findsOneWidget);
    });
  });

  group('Privacy page', () {
    testWidgets('shows every section', (tester) async {
      await _pump(tester, const PrivacyScreen());
      for (final title in <String>[
        l10n.privacyReadsTitle,
        l10n.privacyMemoryTitle,
        l10n.privacyStoredTitle,
        l10n.privacyBackupsTitle,
        l10n.privacyNetworkTitle,
        l10n.privacyNeverTitle,
        l10n.privacyPaymentsTitle,
      ]) {
        await tester.scrollUntilVisible(find.text(title), 200);
        expect(find.text(title), findsOneWidget);
      }
    });
  });

  group('Finish screen', () {
    testWidgets('summary comes from stored aggregates; message uses app name',
        (tester) async {
      final f = _Fixture();
      await f.seed();
      await _pump(
        tester,
        Scaffold(
          body: FinishScreen(
            guideRepository: GuideRepository(),
            linkOpener: const UrlLauncherLinkOpener(),
            sessionController: f.session,
            aggregateStore: f.data,
          ),
        ),
      );

      String count(String key) => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(Key(key)),
              matching: find.byType(Text),
            ),
          )
          .last
          .data!;
      expect(count('finish_summary_unsubscribed'), '1');
      expect(count('finish_summary_still_receiving'), '1');
      expect(count('finish_summary_guides_opened'), '1');
      // Counts only: no sender names, addresses or other content.
      expect(find.textContaining('Sender a.example'), findsNothing);
      expect(find.textContaining('@'), findsNothing);

      final message = l10n.finishPrivacyMessage(AppConfig.appName);
      expect(message, startsWith(AppConfig.appName));
      expect(find.text(message), findsOneWidget);
    });

    testWidgets('wipe button asks first and refreshes the summary',
        (tester) async {
      final f = _Fixture();
      await f.seed();
      await _pump(
        tester,
        Scaffold(
          body: FinishScreen(
            guideRepository: GuideRepository(),
            linkOpener: const UrlLauncherLinkOpener(),
            sessionController: f.session,
            aggregateStore: f.data,
          ),
        ),
      );
      final wipe = find.byKey(const Key('finish_wipe_local_data_button'));
      await tester.ensureVisible(wipe);
      await tester.tap(wipe);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wipe_confirm_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wipe_confirm_dialog_confirm')));
      await tester.pumpAndSettle();

      expect(await f.data.loadAll(), isEmpty);
      expect(f.keychain.values, isEmpty);
      final unsubscribed = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key('finish_summary_unsubscribed')),
              matching: find.byType(Text),
            ),
          )
          .last
          .data;
      expect(unsubscribed, '0');
    });
  });

  group('AppShell', () {
    testWidgets('settings opens from the app bar', (tester) async {
      final f = _Fixture();
      await _pump(
        tester,
        AppShell(
          guideRepository: GuideRepository(),
          sessionController: f.session,
          aggregateStore: f.data,
          syncStateRepository: f.data,
          credentialStore: f.credentials,
          progressStore: f.progress,
        ),
        waitForAssets: true,
      );
      expect(find.text(AppConfig.appName), findsOneWidget);
      await tester.tap(find.byKey(const Key('open_settings')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });
}
