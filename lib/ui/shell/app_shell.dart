import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../onboarding/guide_repository.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/mailbox_connection_tester.dart';
import '../../onboarding/onboarding_session.dart';
import '../../onboarding/wizard_progress_store.dart';
import '../screens/connect_screen.dart';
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

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late final OnboardingSessionController _sessionController;
  late final bool _ownsSessionController;

  @override
  void initState() {
    super.initState();
    _ownsSessionController = widget.sessionController == null;
    _sessionController = widget.sessionController ??
        OnboardingSessionController(progressStore: widget.progressStore);
  }

  @override
  void dispose() {
    if (_ownsSessionController) {
      _sessionController.dispose();
    }
    super.dispose();
  }

  void _openReviewTab() {
    setState(() {
      _selectedIndex = 1;
    });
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
      const ReviewScreen(),
      FinishScreen(
        guideRepository: widget.guideRepository,
        linkOpener: widget.linkOpener,
        sessionController: _sessionController,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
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
