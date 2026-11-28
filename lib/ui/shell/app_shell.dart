import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/inbox_analysis_engine.dart';
import '../../core/app_config.dart';
import '../../core/models/message_header.dart';
import '../../core/models/unsubscribe_record.dart';
import '../../data/app_local_data_store.dart';
import '../../data/local_sync_state_store.dart';
import '../../data/secure_credential_store.dart';
import '../../data/sync_state_repository.dart';
import '../../deletion/deletion_guide_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/guide_repository.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/mailbox_connection_tester.dart';
import '../../onboarding/onboarding_session.dart';
import '../../onboarding/wizard_progress_store.dart';
import '../../privacy/stored_data_report.dart';
import '../../providers/imap/imap_reader_service.dart';
import '../../unsubscribe/unsubscribe_session.dart';
import '../review/review_dashboard_controller.dart';
import '../screens/connect_screen.dart';
import '../screens/finish_screen.dart';
import '../screens/review_screen.dart';
import '../screens/settings_screen.dart';

/// Local stores shared by the onboarding session and the Review controller.
typedef SharedLocalStores = ({
  SenderAggregateStore aggregateStore,
  SyncStateRepository syncStateRepository,
});

/// Resolves the stores that the onboarding session (which wipes local data)
/// and the Review controller (which reads and writes it) must share.
///
/// A store implementing both roles serves both. Any role still missing falls
/// back to one [AppLocalDataStore] created by [createDefault], so with nothing
/// injected (production) both roles get the same on-device store and
/// "Wipe local data" removes exactly what Review persisted.
@visibleForTesting
SharedLocalStores resolveSharedLocalStores({
  SenderAggregateStore? aggregateStore,
  SyncStateRepository? syncStateRepository,
  AppLocalDataStore Function() createDefault = AppLocalDataStore.new,
}) {
  var aggregates = aggregateStore;
  var sync = syncStateRepository;
  if (aggregates == null && sync is SenderAggregateStore) {
    aggregates = sync as SenderAggregateStore;
  }
  if (sync == null && aggregates is SyncStateRepository) {
    sync = aggregates as SyncStateRepository;
  }
  if (aggregates == null || sync == null) {
    final appStore = createDefault();
    aggregates ??= appStore;
    sync ??= appStore;
  }
  return (aggregateStore: aggregates, syncStateRepository: sync);
}

/// Primary scaffold hosting Connect, Review, and Finish destinations.
class AppShell extends StatefulWidget {
  /// Creates the [AppShell].
  const AppShell({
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
  });

  /// Optional guide repository override.
  final GuideRepository? guideRepository;

  /// Source of account-deletion guides (defaults to the bundled guides).
  final DeletionGuideRepository? deletionGuideRepository;

  /// Optional wizard step persistence override.
  final WizardProgressStore? progressStore;

  /// Optional in-app browser launcher override.
  final LinkOpener? linkOpener;

  /// Optional IMAP connection tester override.
  final MailboxConnectionTester? connectionTester;

  /// Optional shared onboarding session controller override.
  final OnboardingSessionController? sessionController;

  /// Optional persisted per-sender aggregate store shared with Finish wipe.
  final SenderAggregateStore? aggregateStore;

  /// Optional sync checkpoint repository shared with Finish wipe.
  final SyncStateRepository? syncStateRepository;

  /// Optional secure credential store override.
  final CredentialStore? credentialStore;

  /// Optional IMAP client factory override for mailbox scanning.
  final ImapClientFactory? clientFactory;

  /// Optional Review flow controller override.
  final ReviewDashboardController? reviewController;

  /// Analysis engine used by default owned [ReviewDashboardController].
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
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late final OnboardingSessionController _sessionController;
  late final bool _ownsSessionController;
  late final ReviewDashboardController _reviewController;
  late final bool _ownsReviewController;
  bool _wasConnected = false;
  int _seenConnectionCount = 0;
  late final SenderAggregateStore _aggregateStore;
  late final SyncStateRepository _syncStateRepository;
  late final CredentialStore _credentialStore;
  late final WizardProgressStore _progressStore;
  int _seenWipeCount = 0;
  int _finishGeneration = 0;

  void _resolveLocalStores() {
    final stores = resolveSharedLocalStores(
      aggregateStore: widget.aggregateStore,
      syncStateRepository: widget.syncStateRepository,
    );
    _aggregateStore = stores.aggregateStore;
    _syncStateRepository = stores.syncStateRepository;
  }

  @override
  void initState() {
    super.initState();
    _resolveLocalStores();
    _credentialStore = widget.credentialStore ?? SecureCredentialStore();
    final aggregates = _aggregateStore;
    // Wizard progress follows the sender data: memory-only when device
    // protection is unavailable.
    _progressStore = widget.progressStore ??
        FileWizardProgressStore(
          storageMode: aggregates is LocalStorageMode
              ? aggregates as LocalStorageMode
              : null,
        );
    _ownsSessionController = widget.sessionController == null;
    _sessionController = widget.sessionController ??
        OnboardingSessionController(
          credentialStore: _credentialStore,
          syncStateRepository: _syncStateRepository,
          progressStore: _progressStore,
          aggregateStore: _aggregateStore,
        );
    _wasConnected = _sessionController.connectedGuide != null;
    _seenConnectionCount = _sessionController.connectionCount;
    _seenWipeCount = _sessionController.wipeCount;
    _sessionController.addListener(_onSessionChanged);

    _ownsReviewController = widget.reviewController == null;
    final effectiveCredStore = _credentialStore;
    _reviewController = widget.reviewController ??
        ReviewDashboardController(
          aggregateStore: _aggregateStore,
          syncStateRepository: _syncStateRepository,
          credentialStore: effectiveCredStore,
          clientFactory: widget.clientFactory,
          analysisEngine: widget.analysisEngine,
          activeProviderId: _sessionController.connectedGuide?.id,
          initialHasCredentials: _wasConnected || widget.scanMailbox != null,
          scanMailbox: widget.scanMailbox,
        );
    if (_ownsReviewController) {
      unawaited(_reviewController.refreshCredentialStatus());
      unawaited(_reviewController.loadFromAggregateStore(quietIfEmpty: true));
    }
  }

  @override
  void dispose() {
    _sessionController.removeListener(_onSessionChanged);
    if (_ownsSessionController) {
      _sessionController.dispose();
    }
    if (_ownsReviewController) {
      _reviewController.dispose();
    }
    super.dispose();
  }

  void _onSessionChanged() {
    final guide = _sessionController.connectedGuide;
    final connected = guide != null;
    if (_sessionController.connectionCount != _seenConnectionCount) {
      _seenConnectionCount = _sessionController.connectionCount;
      // A newly connected mailbox may be a different account: do not continue
      // from the previous account's sync checkpoint.
      _reviewController.requireFullScan();
    }
    if (connected) {
      _reviewController.setActiveProviderId(guide.id);
      _reviewController.setHasStoredCredentials(true);
    }
    if (_sessionController.wipeCount != _seenWipeCount) {
      // Everything was wiped: drop in-memory results too.
      _seenWipeCount = _sessionController.wipeCount;
      _reviewController.reset();
      _reviewController.setHasStoredCredentials(false);
    }
    if (!connected) {
      // Disconnect keeps results; only the credentials are gone.
      unawaited(_reviewController.refreshCredentialStatus());
    }
    _wasConnected = connected;
    if (mounted) {
      setState(() => _finishGeneration++);
    }
  }

  StoredDataInspector get _inspector => StoredDataInspector(
        credentialStore: _credentialStore,
        aggregateStore: _aggregateStore,
        syncStateRepository: _syncStateRepository,
      );

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          sessionController: _sessionController,
          inspector: _inspector,
        ),
      ),
    );
    if (mounted) {
      setState(() => _finishGeneration++);
    }
  }

  void _openConnectTab() {
    setState(() {
      _selectedIndex = 0;
    });
  }

  void _openReviewTab() {
    setState(() {
      _selectedIndex = 1;
    });
    if (!_reviewController.hasResults && _reviewController.canScan) {
      unawaited(_reviewController.scanInbox());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screens = <Widget>[
      ConnectScreen(
        guideRepository: widget.guideRepository,
        progressStore: _progressStore,
        linkOpener: widget.linkOpener,
        connectionTester: widget.connectionTester,
        sessionController: _sessionController,
        onContinueToReview: _openReviewTab,
      ),
      ReviewScreen(
        controller: _reviewController,
        linkOpener: widget.linkOpener,
        deletionGuideRepository: widget.deletionGuideRepository,
        aggregateStore: _aggregateStore,
        analysisEngine: widget.analysisEngine,
        onOpenStillReceiving: widget.onOpenStillReceiving,
        onOpenDeletionGuide: widget.onOpenDeletionGuide,
        onProceedUnsubscribe: widget.onProceedUnsubscribe,
        unsubscribeSessionFactory: widget.unsubscribeSessionFactory,
        onOpenConnect: _openConnectTab,
      ),
      FinishScreen(
        guideRepository: widget.guideRepository,
        linkOpener: widget.linkOpener,
        sessionController: _sessionController,
        aggregateStore: _aggregateStore,
        refreshGeneration: _finishGeneration,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appName),
        actions: <Widget>[
          IconButton(
            key: const Key('open_settings'),
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(index: _selectedIndex, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            if (index == 2) {
              _finishGeneration++;
            }
          });
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.link_outlined),
            selectedIcon: const Icon(Icons.link),
            label: l10n.navConnectLabel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.inbox_outlined),
            selectedIcon: const Icon(Icons.inbox),
            label: l10n.navReviewLabel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.check_circle_outline),
            selectedIcon: const Icon(Icons.check_circle),
            label: l10n.navFinishLabel,
          ),
        ],
      ),
    );
  }
}
