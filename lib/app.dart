import 'package:material_ui/material_ui.dart';

import 'analysis/analysis_models.dart';
import 'analysis/inbox_analysis_engine.dart';
import 'core/models/message_header.dart';
import 'core/models/unsubscribe_record.dart';
import 'core/theme/app_theme.dart';
import 'data/local_sync_state_store.dart';
import 'data/sync_state_repository.dart';
import 'deletion/deletion_guide_repository.dart';
import 'l10n/app_localizations.dart';
import 'onboarding/guide_repository.dart';
import 'onboarding/link_opener.dart';
import 'onboarding/mailbox_connection_tester.dart';
import 'onboarding/onboarding_session.dart';
import 'onboarding/wizard_progress_store.dart';
import 'providers/imap/imap_reader_service.dart';
import 'providers/provider_registry.dart';
import 'ui/review/review_dashboard_controller.dart';
import 'ui/shell/app_shell.dart';
import 'unsubscribe/unsubscribe_session.dart';

/// Localization delegates shared by the app and its widget tests.
///
/// Combines the generated [AppLocalizations.delegate] with the material_ui
/// Material, Cupertino and Widgets delegates. Used instead of
/// `AppLocalizations.localizationsDelegates`, which gen-l10n in Flutter 3.50
/// still builds from the deprecated flutter_localizations delegates.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates =
    <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// Root widget for InboxReset.
class InboxResetApp extends StatelessWidget {
  /// Creates [InboxResetApp] with optional dependency overrides.
  InboxResetApp({
    ProviderRegistry? providerRegistry,
    this.guideRepository,
    this.deletionGuideRepository,
    this.progressStore,
    this.linkOpener,
    this.connectionTester,
    this.sessionController,
    this.aggregateStore,
    this.syncStateRepository,
    this.credentialStore,
    this.clientFactory,
    this.reviewController,
    this.analysisEngine = const InboxAnalysisEngine(),
    this.scanMailbox,
    this.onOpenStillReceiving,
    this.onOpenDeletionGuide,
    this.onProceedUnsubscribe,
    this.unsubscribeSessionFactory,
    super.key,
  }) : providerRegistry = providerRegistry ?? ProviderRegistry.withDefaults();

  /// Active registry of email providers for this app instance.
  final ProviderRegistry providerRegistry;

  /// Optional guide repository override for onboarding guides.
  final GuideRepository? guideRepository;

  /// Source of account-deletion guides (defaults to the bundled guides).
  final DeletionGuideRepository? deletionGuideRepository;

  /// Optional wizard progress store override.
  final WizardProgressStore? progressStore;

  /// Optional in-app browser launcher override.
  final LinkOpener? linkOpener;

  /// Optional IMAP connection tester override.
  final MailboxConnectionTester? connectionTester;

  /// Optional onboarding session controller override.
  final OnboardingSessionController? sessionController;

  /// Optional persisted per-sender aggregate store.
  final SenderAggregateStore? aggregateStore;

  /// Optional sync checkpoint repository override.
  final SyncStateRepository? syncStateRepository;

  /// Optional secure credential store override.
  final CredentialStore? credentialStore;

  /// Optional IMAP client factory override for mailbox scanning.
  final ImapClientFactory? clientFactory;

  /// Optional Review flow controller override.
  final ReviewDashboardController? reviewController;

  /// Local analysis engine used by the shell review controller.
  final InboxAnalysisEngine analysisEngine;

  /// Optional local mailbox header scan callback invoked after connecting.
  final Future<List<MessageHeader>> Function()? scanMailbox;

  /// Optional callback opening Step 6 (Still receiving).
  final VoidCallback? onOpenStillReceiving;

  /// Optional callback opening Step 7 (Delete my account guide).
  final void Function(SenderAnalysis? sender)? onOpenDeletionGuide;

  /// Optional callback handed selected senders for Step 8 execution.
  final void Function(List<SenderAnalysis> selected)? onProceedUnsubscribe;

  /// Builds unsubscribe batches; tests and the screenshot driver inject
  /// fakes. Defaults to the real flow.
  @visibleForTesting
  final Future<UnsubscribeSession> Function(
    List<SenderAnalysis> senders,
    Future<void> Function(Map<String, UnsubscribeRecord> records) onRecords,
  )? unsubscribeSessionFactory;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AppShell(
        guideRepository: guideRepository,
        deletionGuideRepository: deletionGuideRepository,
        progressStore: progressStore,
        linkOpener: linkOpener,
        connectionTester: connectionTester,
        sessionController: sessionController,
        aggregateStore: aggregateStore,
        syncStateRepository: syncStateRepository,
        credentialStore: credentialStore,
        clientFactory: clientFactory,
        reviewController: reviewController,
        analysisEngine: analysisEngine,
        scanMailbox: scanMailbox,
        onOpenStillReceiving: onOpenStillReceiving,
        onOpenDeletionGuide: onOpenDeletionGuide,
        onProceedUnsubscribe: onProceedUnsubscribe,
        unsubscribeSessionFactory: unsubscribeSessionFactory,
      ),
    );
  }
}
