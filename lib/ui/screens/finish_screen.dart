import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../data/local_sync_state_store.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/guide_repository.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/onboarding_session.dart';
import '../../onboarding/provider_guides.dart';
import '../../privacy/finish_summary.dart';
import '../privacy/data_actions.dart';
import 'finish_cleanup_tile.dart';

/// Finish & Clean-up screen: a local summary, per-provider steps to remove
/// the app password, the privacy message and the wipe action.
class FinishScreen extends StatefulWidget {
  /// Creates a [FinishScreen].
  const FinishScreen({
    this.guideRepository,
    this.linkOpener,
    this.sessionController,
    this.aggregateStore,
    this.refreshGeneration = 0,
    super.key,
  });

  /// Stored sender aggregates, the only source of the summary.
  final SenderAggregateStore? aggregateStore;

  /// Bumped by the shell when the tab is shown, to recompute the summary.
  final int refreshGeneration;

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
  FinishSummary? _summary;

  @override
  void initState() {
    super.initState();
    widget.sessionController?.addListener(_onSessionChanged);
    unawaited(_loadGuides());
    unawaited(_loadSummary());
  }

  Future<void> _loadSummary() async {
    final store = widget.aggregateStore;
    if (store == null) {
      return;
    }
    FinishSummary summary;
    try {
      summary = FinishSummary.fromAggregates(await store.loadAll());
    } on Object {
      summary = FinishSummary.fromAggregates(const <SenderAggregate>[]);
    }
    if (mounted) {
      setState(() => _summary = summary);
    }
  }

  @override
  void didUpdateWidget(covariant FinishScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionController != widget.sessionController) {
      oldWidget.sessionController?.removeListener(_onSessionChanged);
      widget.sessionController?.addListener(_onSessionChanged);
    }
    if (oldWidget.refreshGeneration != widget.refreshGeneration ||
        oldWidget.aggregateStore != widget.aggregateStore) {
      unawaited(_loadSummary());
    }
  }

  @override
  void dispose() {
    widget.sessionController?.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    unawaited(_loadSummary());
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
    final session = widget.sessionController;
    if (session == null) {
      return;
    }
    setState(() {
      _wiping = true;
    });
    await confirmAndWipeAllLocalData(context, session);
    if (!mounted) {
      return;
    }
    setState(() {
      _wiping = false;
    });
    await _loadSummary();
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
              if (_summary case final summary?) ...<Widget>[
                _SummaryCard(summary: summary),
                const SizedBox(height: 16),
              ],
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
              Card(
                key: const Key('finish_privacy_message'),
                elevation: 0,
                color: colors.secondaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.shield_outlined,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.finishPrivacyMessage(AppConfig.appName),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final FinishSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final rows = <(Key, String, int)>[
      (
        const Key('finish_summary_unsubscribed'),
        l10n.finishSummaryUnsubscribed,
        summary.unsubscribed,
      ),
      (
        const Key('finish_summary_still_receiving'),
        l10n.finishSummaryStillReceiving,
        summary.stillReceiving,
      ),
      (
        const Key('finish_summary_guides_opened'),
        l10n.finishSummaryGuidesOpened,
        summary.guidesOpened,
      ),
    ];
    return Card(
      key: const Key('finish_summary'),
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.finishSummaryTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final (key, label, count) in rows)
              MergeSemantics(
                key: key,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(label, style: theme.textTheme.bodyLarge),
                      ),
                      Text(
                        '$count',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              l10n.finishSummaryNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
