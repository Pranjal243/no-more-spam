import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/inbox_analysis_engine.dart';
import '../../core/models/message_header.dart';
import '../../data/local_sync_state_store.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/guide_repository.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/mailbox_connection_tester.dart';
import '../../onboarding/onboarding_session.dart';
import '../../onboarding/wizard_progress_store.dart';
import '../review/review_dashboard_controller.dart';
import '../screens/connect_screen.dart';
import '../screens/debug_analysis_screen.dart';
import '../screens/finish_screen.dart';
import '../screens/review_screen.dart';

/// Primary scaffold hosting Connect, Review, and Finish destinations.
class AppShell extends StatefulWidget {
  /// Creates the [AppShell].
  const AppShell({
    this.guideRepository,
    this.progressStore,
    this.linkOpener,
    this.connectionTester,
    this.sessionController,
    this.aggregateStore,
    this.reviewController,
    this.analysisEngine = const InboxAnalysisEngine(),
    this.scanMailbox,
    this.onOpenStillReceiving,
    this.onOpenDeletionGuide,
    this.onProceedUnsubscribe,
    super.key,
  });

  /// Optional guide repository override.
  final GuideRepository? guideRepository;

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

  @override
  void initState() {
    super.initState();
    _ownsSessionController = widget.sessionController == null;
    _sessionController = widget.sessionController ??
        OnboardingSessionController(
          progressStore: widget.progressStore,
          aggregateStore: widget.aggregateStore,
        );
    _wasConnected = _sessionController.connectedGuide != null;
    _sessionController.addListener(_onSessionChanged);

    _ownsReviewController = widget.reviewController == null;
    _reviewController = widget.reviewController ??
        ReviewDashboardController(
          aggregateStore: widget.aggregateStore,
          analysisEngine: widget.analysisEngine,
          scanMailbox: widget.scanMailbox,
        );
    if (_ownsReviewController && widget.aggregateStore != null) {
      unawaited(_reviewController.loadFromAggregateStore());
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
    final connected = _sessionController.connectedGuide != null;
    if (_wasConnected && !connected) {
      _reviewController.reset();
    }
    _wasConnected = connected;
  }

  void _openReviewTab() {
    setState(() {
      _selectedIndex = 1;
    });
    if (!_reviewController.hasResults && _reviewController.canScan) {
      unawaited(_reviewController.scanInbox());
    }
  }

  void _openDebugAnalysisScreen() {
    if (!kDebugMode) {
      return;
    }
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => DebugAnalysisScreen(
            aggregateStore: widget.aggregateStore,
            analysisEngine: widget.analysisEngine,
            activeProviderId: _sessionController.connectedGuide?.id,
            scanMailbox: widget.scanMailbox,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screens = <Widget>[
      ConnectScreen(
        guideRepository: widget.guideRepository,
        progressStore: widget.progressStore,
        linkOpener: widget.linkOpener,
        connectionTester: widget.connectionTester,
        sessionController: _sessionController,
        onContinueToReview: _openReviewTab,
      ),
      ReviewScreen(
        controller: _reviewController,
        aggregateStore: widget.aggregateStore,
        analysisEngine: widget.analysisEngine,
        onOpenStillReceiving: widget.onOpenStillReceiving,
        onOpenDeletionGuide: widget.onOpenDeletionGuide,
        onProceedUnsubscribe: widget.onProceedUnsubscribe,
      ),
      FinishScreen(
        guideRepository: widget.guideRepository,
        linkOpener: widget.linkOpener,
        sessionController: _sessionController,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: kDebugMode
            ? <Widget>[
                IconButton(
                  key: const Key('debug_analysis_nav_button'),
                  tooltip: 'Debug Scan Inspector',
                  icon: const Icon(Icons.bug_report_outlined),
                  onPressed: _openDebugAnalysisScreen,
                ),
              ]
            : null,
      ),
      body: SafeArea(
        child: IndexedStack(index: _selectedIndex, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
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
