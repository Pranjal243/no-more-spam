import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../onboarding/guide_repository.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/onboarding_session.dart';
import '../../onboarding/provider_guides.dart';
import 'finish_cleanup_tile.dart';

/// Finish & Clean-up screen hosting per-provider revocation and wipe actions.
class FinishScreen extends StatefulWidget {
  /// Creates a [FinishScreen].
  const FinishScreen({
    this.guideRepository,
    this.linkOpener,
    this.sessionController,
    super.key,
  });

  /// Optional guide repository override.
  final GuideRepository? guideRepository;

  /// Optional in-app browser launcher override.
  final LinkOpener? linkOpener;

  /// Shared session state providing connected provider and wipe action.
  final OnboardingSessionController? sessionController;

  @override
  State<FinishScreen> createState() => _FinishScreenState();
}

class _FinishScreenState extends State<FinishScreen> {
  final GuideRepository _defaultRepository = GuideRepository();
  final LinkOpener _defaultLinkOpener = const UrlLauncherLinkOpener();

  GuideRepository get _repository =>
      widget.guideRepository ?? _defaultRepository;
  LinkOpener get _linkOpener => widget.linkOpener ?? _defaultLinkOpener;

  ProviderGuideCatalog? _catalog;
  ProviderGuide? _selectedGuide;
  bool _wiping = false;

  @override
  void initState() {
    super.initState();
    widget.sessionController?.addListener(_onSessionChanged);
    unawaited(_loadGuides());
  }

  @override
  void didUpdateWidget(covariant FinishScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionController != widget.sessionController) {
      oldWidget.sessionController?.removeListener(_onSessionChanged);
      widget.sessionController?.addListener(_onSessionChanged);
    }
  }

  @override
  void dispose() {
    widget.sessionController?.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    final connected = widget.sessionController?.connectedGuide;
    if (connected != null && mounted) {
      setState(() {
        _selectedGuide = connected;
      });
    }
  }

  Future<void> _loadGuides() async {
    final result = await _repository.loadCatalog(refreshRemote: false);
    if (!mounted) {
      return;
    }
    final connected = widget.sessionController?.connectedGuide;
    setState(() {
      _catalog = result.catalog;
      _selectedGuide = connected ??
          _selectedGuide ??
          (result.catalog.providers.isNotEmpty
              ? result.catalog.providers.first
              : null);
    });
  }

  Future<void> _wipeLocalData() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _wiping = true;
    });
    await widget.sessionController?.wipeAll();
    if (!mounted) {
      return;
    }
    setState(() {
      _wiping = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.finishWipeSuccessMessage)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final providers = _catalog?.providers ?? const <ProviderGuide>[];
    final activeGuide =
        widget.sessionController?.connectedGuide ?? _selectedGuide;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Icon(
                Icons.cleaning_services_outlined,
                size: 44,
                color: colors.primary,
                semanticLabel: l10n.finishPlaceholderTitle,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.finishPlaceholderTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.finishPlaceholderBody,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (activeGuide != null)
                FinishCleanupTile(
                  guide: activeGuide,
                  linkOpener: _linkOpener,
                  availableGuides: providers,
                  onSelectGuide: (guide) {
                    setState(() {
                      _selectedGuide = guide;
                    });
                  },
                ),
              const SizedBox(height: 16),
              if (widget.sessionController != null)
                OutlinedButton.icon(
                  key: const Key('finish_wipe_local_data_button'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _wiping ? null : _wipeLocalData,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(l10n.finishWipeButtonLabel),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
