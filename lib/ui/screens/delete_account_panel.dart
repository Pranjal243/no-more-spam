import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../deletion/deletion_guide.dart';
import '../../deletion/deletion_guide_repository.dart';
import '../../deletion/guide_feedback_links.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/link_opener.dart';
import '../review/review_formatters.dart';

/// Opens the Delete-account panel. With [senderDomain] it shows the guide
/// for that sender (matched on its registrable domain) or the general
/// fallback; without it, the list of guides plus the fallback.
Future<void> showDeleteAccountPanel(
  BuildContext context, {
  required DeletionGuideRepository repository,
  required LinkOpener linkOpener,
  String? senderDomain,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) => DeleteAccountPanel(
        repository: repository,
        linkOpener: linkOpener,
        senderDomain: senderDomain,
        scrollController: scrollController,
      ),
    ),
  );
}

/// Content of the Delete-account panel.
class DeleteAccountPanel extends StatefulWidget {
  /// Creates a [DeleteAccountPanel].
  const DeleteAccountPanel({
    required this.repository,
    required this.linkOpener,
    this.senderDomain,
    this.scrollController,
    super.key,
  });

  /// Source of deletion guides.
  final DeletionGuideRepository repository;

  /// Opens official pages and GitHub issues in an in-app browser tab.
  final LinkOpener linkOpener;

  /// Sender domain to match, or `null` for the guide list.
  final String? senderDomain;

  /// Scroll controller from the surrounding sheet.
  final ScrollController? scrollController;

  @override
  State<DeleteAccountPanel> createState() => _DeleteAccountPanelState();
}

class _DeleteAccountPanelState extends State<DeleteAccountPanel> {
  late final Future<DeletionGuideLibrary> _library = widget.repository.load();
  DeletionGuide? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<DeletionGuideLibrary>(
      future: _library,
      builder: (context, snapshot) {
        final library = snapshot.data;
        if (library == null) {
          return Center(
            child: Semantics(
              liveRegion: true,
              child: Text(
                snapshot.hasError
                    ? l10n.deletePanelGenericTitle
                    : l10n.deletePanelLoading,
              ),
            ),
          );
        }
        final Widget body;
        final domain = widget.senderDomain;
        if (domain != null) {
          final guide = library.matcher.match(domain);
          body = guide != null
              ? _GuideView(guide: guide, linkOpener: widget.linkOpener)
              : _FallbackView(
                  registrableDomain:
                      library.matcher.registrableDomainOf(domain),
                  linkOpener: widget.linkOpener,
                );
        } else if (_picked case final picked?) {
          body = _GuideView(
            guide: picked,
            linkOpener: widget.linkOpener,
            onBack: () => setState(() => _picked = null),
          );
        } else {
          body = _GuideList(
            guides: library.catalog.guides,
            linkOpener: widget.linkOpener,
            onPick: (guide) => setState(() => _picked = guide),
          );
        }
        return ListView(
          key: const Key('delete_panel'),
          controller: widget.scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: <Widget>[body],
        );
      },
    );
  }
}

String _difficultyLabel(AppLocalizations l10n, DeletionDifficulty d) =>
    switch (d) {
      DeletionDifficulty.easy => l10n.deleteDifficultyEasy,
      DeletionDifficulty.medium => l10n.deleteDifficultyMedium,
      DeletionDifficulty.hard => l10n.deleteDifficultyHard,
      DeletionDifficulty.contactSupport => l10n.deleteDifficultyContactSupport,
    };

class _GuideView extends StatelessWidget {
  const _GuideView({
    required this.guide,
    required this.linkOpener,
    this.onBack,
  });

  final DeletionGuide guide;
  final LinkOpener linkOpener;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final official = guide.officialUrl;
    final date = formatShortDate(guide.lastVerified);
    final warnings = <String>[
      if (guide.warnings.exportDataFirst) l10n.deleteWarningExport,
      if (guide.warnings.cancelPaidSubscriptions)
        l10n.deleteWarningSubscriptions,
      if (guide.warnings.gracePeriod case final grace?) grace,
    ];

    return Column(
      key: Key('deletion_guide_${guide.slug}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (onBack != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
              label: Text(l10n.deletePanelBackToList),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ),
        Semantics(
          header: true,
          child: Text(
            l10n.deletePanelTitle(guide.platform),
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 4),
        Text(guide.description, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            if (!guide.verified)
              Chip(
                key: const Key('deletion_unverified_label'),
                avatar: Icon(
                  Icons.report_outlined,
                  size: 18,
                  color: scheme.onErrorContainer,
                ),
                label: Text(l10n.deletePanelUnverified),
                labelStyle: TextStyle(color: scheme.onErrorContainer),
                backgroundColor: scheme.errorContainer,
                side: BorderSide.none,
              ),
            Chip(
              key: const Key('deletion_difficulty'),
              label: Text(
                l10n.deletePanelDifficulty(
                  _difficultyLabel(l10n, guide.difficulty),
                ),
              ),
            ),
          ],
        ),
        if (!guide.verified) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            l10n.deletePanelUnverifiedBody,
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (warnings.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _Heading(l10n.deletePanelWarningsTitle),
          for (final warning in warnings)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 20,
                    color: scheme.tertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(warning)),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        _Heading(l10n.deletePanelStepsTitle),
        _NumberedSteps(steps: guide.steps, keyPrefix: 'deletion_step'),
        if (guide.note case final note?) ...<Widget>[
          const SizedBox(height: 12),
          _Heading(l10n.deletePanelNote),
          Text(note, key: const Key('deletion_note')),
        ],
        if (official != null) ...<Widget>[
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('deletion_open_official'),
            onPressed: () => unawaited(linkOpener.openInAppBrowser(official)),
            icon: const Icon(Icons.open_in_browser),
            label: Text(l10n.deletePanelOpenOfficial(official.host)),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
        if (guide.difficulty == DeletionDifficulty.contactSupport) ...<Widget>[
          const SizedBox(height: 16),
          _ErasureTemplateCard(company: guide.platform),
        ],
        const SizedBox(height: 16),
        Text(
          guide.verified
              ? l10n.deletePanelLastVerified(date)
              : l10n.deletePanelDrafted(date),
          key: const Key('deletion_last_verified'),
          style: theme.textTheme.bodySmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('deletion_report_outdated'),
            onPressed: () => unawaited(
              linkOpener.openInAppBrowser(
                GuideFeedbackLinks.reportOutdated(guide),
              ),
            ),
            icon: const Icon(Icons.flag_outlined),
            label: Text(l10n.deletePanelReportOutdated),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ),
      ],
    );
  }
}

class _FallbackView extends StatelessWidget {
  const _FallbackView({
    required this.registrableDomain,
    required this.linkOpener,
    this.showTitle = true,
  });

  final String? registrableDomain;
  final LinkOpener linkOpener;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final domain = registrableDomain;
    final suggest =
        domain == null ? null : GuideFeedbackLinks.suggestGuide(domain);

    return Column(
      key: const Key('deletion_fallback'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showTitle)
          Semantics(
            header: true,
            child: Text(
              domain == null
                  ? l10n.deletePanelGenericTitle
                  : l10n.deletePanelNoGuideTitle(domain),
              style: theme.textTheme.titleLarge,
            ),
          ),
        const SizedBox(height: 12),
        _Heading(l10n.deletePanelGenericStepsTitle),
        _NumberedSteps(
          steps: <String>[
            l10n.deleteGenericStep1,
            l10n.deleteGenericStep2,
            l10n.deleteGenericStep3,
            l10n.deleteGenericStep4,
          ],
          keyPrefix: 'deletion_generic_step',
        ),
        const SizedBox(height: 16),
        _ErasureTemplateCard(company: domain),
        if (suggest != null && domain != null) ...<Widget>[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('deletion_suggest_guide'),
              onPressed: () => unawaited(linkOpener.openInAppBrowser(suggest)),
              icon: const Icon(Icons.add_comment_outlined),
              label: Text(l10n.deletePanelSuggestGuide(domain)),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ),
        ],
      ],
    );
  }
}

class _GuideList extends StatelessWidget {
  const _GuideList({
    required this.guides,
    required this.linkOpener,
    required this.onPick,
  });

  final List<DeletionGuide> guides;
  final LinkOpener linkOpener;
  final ValueChanged<DeletionGuide> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sorted = <DeletionGuide>[...guides]..sort(
        (a, b) => a.platform.toLowerCase().compareTo(b.platform.toLowerCase()),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            l10n.deletePanelGenericTitle,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 12),
        _Heading(l10n.deletePanelAllGuidesTitle),
        for (final guide in sorted)
          ListTile(
            key: Key('deletion_list_${guide.slug}'),
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            title: Text(guide.platform),
            subtitle: Text(
              guide.verified
                  ? _difficultyLabel(l10n, guide.difficulty)
                  : '${_difficultyLabel(l10n, guide.difficulty)} · '
                      '${l10n.deletePanelUnverified}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onPick(guide),
          ),
        const Divider(height: 32),
        _Heading(l10n.deletePanelNotListed),
        _FallbackView(
          registrableDomain: null,
          linkOpener: linkOpener,
          showTitle: false,
        ),
      ],
    );
  }
}

class _ErasureTemplateCard extends StatefulWidget {
  const _ErasureTemplateCard({required this.company});

  /// Company name or domain, or `null` to leave a placeholder.
  final String? company;

  @override
  State<_ErasureTemplateCard> createState() => _ErasureTemplateCardState();
}

class _ErasureTemplateCardState extends State<_ErasureTemplateCard> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subject = l10n.erasureTemplateSubject;
    final body = l10n.erasureTemplateBody(widget.company ?? '[company name]');
    return Container(
      key: const Key('deletion_template'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Heading(l10n.deletePanelTemplateTitle),
          Text(
            l10n.deletePanelTemplateHint(AppConfig.appName),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          SelectableText(
            '$subject\n\n$body',
            key: const Key('deletion_template_text'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              FilledButton.tonalIcon(
                key: const Key('deletion_copy_template'),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: 'Subject: $subject\n\n$body'),
                  );
                  if (mounted) {
                    setState(() => _copied = true);
                  }
                },
                icon: const Icon(Icons.copy),
                label: Text(l10n.deletePanelCopyTemplate),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
              const SizedBox(width: 12),
              if (_copied)
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.deletePanelCopied,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.titleSmall),
        ),
      );
}

class _NumberedSteps extends StatelessWidget {
  const _NumberedSteps({required this.steps, required this.keyPrefix});

  final List<String> steps;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < steps.length; i++)
          Padding(
            key: Key('${keyPrefix}_${i + 1}'),
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 28,
                  child: Text(
                    '${i + 1}.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(child: Text(steps[i])),
              ],
            ),
          ),
      ],
    );
  }
}
