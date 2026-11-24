import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../onboarding/guide_repository.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/mailbox_connection_tester.dart';
import '../../onboarding/onboarding_session.dart';
import '../../onboarding/provider_guides.dart';
import '../../onboarding/wizard_progress_store.dart';
import 'guide_wizard_screen.dart';
import 'provider_tiles_screen.dart';

/// Hosts the data-driven Connect onboarding flow (tiles + step wizard).
class ConnectScreen extends StatefulWidget {
  /// Creates a [ConnectScreen].
  const ConnectScreen({
    this.guideRepository,
    this.progressStore,
    this.linkOpener,
    this.connectionTester,
    this.sessionController,
    this.onContinueToReview,
    super.key,
  });

  /// Optional guide repository override (defaults to bundled + safe refresh).
  final GuideRepository? guideRepository;

  /// Optional wizard progress persistence override.
  final WizardProgressStore? progressStore;

  /// Optional in-app browser launcher override.
  final LinkOpener? linkOpener;

  /// Optional IMAP connection tester override.
  final MailboxConnectionTester? connectionTester;

  /// Shared session state updated once a connection succeeds.
  final OnboardingSessionController? sessionController;

  /// Callback invoked when the user taps "Continue to Review" after success.
  final VoidCallback? onContinueToReview;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final GuideRepository _defaultRepository = GuideRepository();
  final WizardProgressStore _defaultProgressStore = FileWizardProgressStore();
  final LinkOpener _defaultLinkOpener = const UrlLauncherLinkOpener();
  final MailboxConnectionTester _defaultConnectionTester =
      ImapMailboxConnectionTester();

  GuideRepository get _repository =>
      widget.guideRepository ?? _defaultRepository;
  WizardProgressStore get _progressStore =>
      widget.progressStore ?? _defaultProgressStore;
  LinkOpener get _linkOpener => widget.linkOpener ?? _defaultLinkOpener;
  MailboxConnectionTester get _connectionTester =>
      widget.connectionTester ?? _defaultConnectionTester;

  ProviderGuideCatalog? _catalog;
  ProviderGuide? _activeGuide;
  int _restoredStepIndex = 0;
  String _sessionEmail = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final result = await _repository.loadCatalog();
    final saved = await _progressStore.load();
    if (!mounted) {
      return;
    }

    ProviderGuide? restoredGuide;
    var restoredStep = 0;
    if (saved != null) {
      final matched = result.catalog.byId(saved.guideId);
      if (matched != null &&
          saved.stepIndex >= 0 &&
          saved.stepIndex < matched.steps.length) {
        restoredGuide = matched;
        restoredStep = saved.stepIndex;
      }
    }

    setState(() {
      _catalog = result.catalog;
      _activeGuide = restoredGuide;
      _restoredStepIndex = restoredStep;
      _loading = false;
    });
  }

  void _startGuide(ProviderGuide guide, String email) {
    setState(() {
      _activeGuide = guide;
      _restoredStepIndex = 0;
      _sessionEmail = email;
    });
  }

  void _exitGuide() {
    setState(() {
      _activeGuide = null;
      _restoredStepIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _catalog == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final activeGuide = _activeGuide;
    if (activeGuide != null) {
      return GuideWizardScreen(
        guide: activeGuide,
        progressStore: _progressStore,
        linkOpener: _linkOpener,
        connectionTester: _connectionTester,
        initialStepIndex: _restoredStepIndex,
        initialEmail: _sessionEmail,
        onEmailChanged: (email) {
          _sessionEmail = email;
        },
        onExitToProviders: _exitGuide,
        onConnected: (guide) {
          widget.sessionController?.markConnected(guide);
        },
        onContinueToReview: widget.onContinueToReview,
      );
    }

    return ProviderTilesScreen(
      catalog: _catalog!,
      initialEmail: _sessionEmail,
      onStartGuide: _startGuide,
    );
  }
}
