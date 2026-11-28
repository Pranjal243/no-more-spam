// Plain test(): reads pubspec.yaml and the ARB file from the repo.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';

Map<String, dynamic> _arb() =>
    jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
        as Map<String, dynamic>;

const List<String> _step8Keys = <String>[
  'finishSummaryTitle',
  'finishSummaryUnsubscribed',
  'finishSummaryStillReceiving',
  'finishSummaryGuidesOpened',
  'finishSummaryNote',
  'finishPrivacyMessage',
  'wipeConfirmTitle',
  'wipeConfirmBody',
  'wipeConfirmAction',
  'wipeFailedMessage',
  'dialogCancel',
  'settingsTitle',
  'settingsDisconnectTitle',
  'settingsDisconnectSubtitle',
  'settingsNoMailbox',
  'disconnectConfirmTitle',
  'disconnectConfirmBody',
  'disconnectConfirmAction',
  'disconnectDoneMessage',
  'settingsWipeTitle',
  'settingsWipeSubtitle',
  'settingsPrivacyTitle',
  'settingsPrivacySubtitle',
  'settingsAboutTitle',
  'settingsVersion',
  'settingsLicensesTitle',
  'storedDataTitle',
  'storedDataCredentials',
  'storedDataCredentialsYes',
  'storedDataCredentialsNo',
  'storedDataSenders',
  'storedDataLastScan',
  'storedDataNever',
  'storedDataProtection',
  'storedDataProtected',
  'storedDataMemoryOnly',
  'storedDataUnknown',
  'storedDataFootnote',
  'privacyTitle',
  'privacyIntro',
  'privacyNoAccounts',
  'privacyReadsTitle',
  'privacyReadsBody',
  'privacyMemoryTitle',
  'privacyMemoryBody',
  'privacyStoredTitle',
  'privacyStoredBody',
  'privacyBackupsTitle',
  'privacyBackupsBody',
  'privacyNetworkTitle',
  'privacyNetworkBody',
  'privacyNeverTitle',
  'privacyNeverBody',
  'privacyPaymentsTitle',
  'privacyPaymentsBody',
  'privacyContact',
];

void main() {
  test('AppConfig version matches pubspec.yaml', () {
    final match = RegExp(r'^version:\s*(\S+)\+(\S+)\s*$', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(match, isNotNull);
    expect(AppConfig.versionName, match!.group(1));
    expect(AppConfig.buildNumber, match.group(2));
  });

  test('the app name is never hard-coded in localised strings', () {
    final arb = _arb();
    for (final entry in arb.entries) {
      if (entry.key.startsWith('@')) {
        continue;
      }
      expect(
        entry.value as String,
        isNot(contains(AppConfig.appName)),
        reason: '${entry.key} should use the {appName} placeholder',
      );
    }
  });

  test('every Step 8 string is localised and not empty', () {
    final arb = _arb();
    for (final key in _step8Keys) {
      expect(arb[key], isA<String>(), reason: key);
      expect((arb[key] as String).trim(), isNotEmpty, reason: key);
      expect(arb['@$key'], isA<Map<String, dynamic>>(), reason: key);
    }
  });

  test('Finish message reads as specified with the configured name', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(
      l10n.finishPrivacyMessage(AppConfig.appName),
      '${AppConfig.appName} keeps nothing about you on a server. When you '
      'are done, remove the app password at your email provider and, if you '
      'bought Pro, cancel the subscription in Google Play or the App Store. '
      'Uninstalling the app removes everything it stored on this device.',
    );
    expect(l10n.finishPrivacyMessage('X'), startsWith('X keeps nothing'));
    expect(
      l10n.privacyNoAccounts,
      contains('There are no user accounts'),
    );
  });
}
