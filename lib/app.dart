import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'onboarding/guide_repository.dart';
import 'onboarding/link_opener.dart';
import 'onboarding/mailbox_connection_tester.dart';
import 'onboarding/onboarding_session.dart';
import 'onboarding/wizard_progress_store.dart';
import 'providers/provider_registry.dart';
import 'ui/shell/app_shell.dart';

/// Root widget for InboxReset.
class InboxResetApp extends StatelessWidget {
  /// Creates [InboxResetApp] with optional dependency overrides.
  InboxResetApp({
    ProviderRegistry? providerRegistry,
    this.guideRepository,
    this.progressStore,
    this.linkOpener,
    this.connectionTester,
    this.sessionController,
    super.key,
  }) : providerRegistry = providerRegistry ?? ProviderRegistry.withDefaults();

  /// Active registry of email providers for this app instance.
  final ProviderRegistry providerRegistry;

  /// Optional guide repository override for onboarding guides.
  final GuideRepository? guideRepository;

  /// Optional wizard progress store override.
  final WizardProgressStore? progressStore;

  /// Optional in-app browser launcher override.
  final LinkOpener? linkOpener;

  /// Optional IMAP connection tester override.
  final MailboxConnectionTester? connectionTester;

  /// Optional onboarding session controller override.
  final OnboardingSessionController? sessionController;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AppShell(
        guideRepository: guideRepository,
        progressStore: progressStore,
        linkOpener: linkOpener,
        connectionTester: connectionTester,
        sessionController: sessionController,
      ),
    );
  }
}
