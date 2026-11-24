import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/provider_guides.dart';
import '../onboarding/guide_icon_mapper.dart';

/// Displays per-provider instructions and deep links to revoke app passwords.
class FinishCleanupTile extends StatelessWidget {
  /// Creates a [FinishCleanupTile].
  const FinishCleanupTile({
    required this.guide,
    required this.linkOpener,
    this.availableGuides = const <ProviderGuide>[],
    this.onSelectGuide,
    super.key,
  });

  /// Active provider guide whose cleanup instructions are shown.
  final ProviderGuide guide;

  /// Opener used to launch the provider security page in an in-app browser tab.
  final LinkOpener linkOpener;

  /// Optional list of guides enabling switching provider instructions.
  final List<ProviderGuide> availableGuides;

  /// Callback invoked when the user switches to a different provider guide.
  final ValueChanged<ProviderGuide>? onSelectGuide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final cleanup = guide.cleanup;
    final deepLink = cleanup?.url ?? _fallbackUrl(guide);
    final linkLabel = cleanup?.urlLabel ?? guide.displayName;
    final steps = cleanup?.steps ?? const <String>[];

    return Card(
      key: Key('finish_cleanup_tile_${guide.id}'),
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
            Row(
              children: <Widget>[
                Icon(guideIconForName(guide.icon), color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    cleanup?.title ?? l10n.finishRevokeSectionTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (availableGuides.length > 1 &&
                onSelectGuide != null) ...<Widget>[
              const SizedBox(height: 12),
              Semantics(
                label: l10n.finishProviderPickerLabel,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final item in availableGuides)
                      ChoiceChip(
                        key: Key('finish_provider_chip_${item.id}'),
                        label: Text(item.displayName),
                        selected: item.id == guide.id,
                        onSelected: (_) => onSelectGuide!(item),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            for (var i = 0; i < steps.length; i++) ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${i + 1}.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(steps[i], style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            ],
            if (deepLink != null) ...<Widget>[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                key: const Key('finish_open_revoke_link_button'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () async {
                  final ok = await linkOpener.openInAppBrowser(deepLink);
                  if (!context.mounted || ok) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.wizardOpenBrowserFailed)),
                  );
                },
                icon: const Icon(Icons.open_in_browser),
                label: Text(linkLabel),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              l10n.finishLastVerified(guide.lastVerified),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Uri? _fallbackUrl(ProviderGuide guide) {
    for (final step in guide.steps) {
      if (step.type == GuideStepType.openUrl && step.url != null) {
        return step.url;
      }
    }
    return null;
  }
}
