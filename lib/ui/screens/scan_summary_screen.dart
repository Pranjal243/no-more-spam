import 'package:flutter/material.dart';

import '../../analysis/analysis_models.dart';
import '../../l10n/app_localizations.dart';
import '../review/review_formatters.dart';

/// Free post-scan summary shown immediately after the first local inbox scan.
///
/// Displays subscriptions found, estimated emails per month, Noise Score, and
/// the top 5 noisiest senders, with a primary CTA into the Review dashboard.
class ScanSummaryScreen extends StatelessWidget {
  /// Creates a [ScanSummaryScreen].
  const ScanSummaryScreen({
    required this.subscriptionsFound,
    required this.totalMonthlyEmails,
    required this.noiseScore,
    required this.noiseLevel,
    required this.topSenders,
    required this.onReviewAndUnsubscribe,
    super.key,
  });

  /// Total subscription and mailing-list senders identified.
  final int subscriptionsFound;

  /// Estimated total emails arriving per month across grouped senders.
  final double totalMonthlyEmails;

  /// Overall inbox Noise Score in `[0, 100]`.
  final int noiseScore;

  /// Qualitative summary band corresponding to [noiseScore].
  final InboxNoiseLevel noiseLevel;

  /// Up to top 5 noisiest senders shown in the snapshot.
  final List<SenderAnalysis> topSenders;

  /// Invoked when the user taps "Review and unsubscribe".
  final VoidCallback onReviewAndUnsubscribe;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final visibleTop = topSenders.take(5).toList(growable: false);
    final noiseColors = noiseBadgeColors(scheme, noiseLevel);
    final noiseLevelText = localizedNoiseLevel(l10n, noiseLevel);

    return Column(
      children: <Widget>[
        Expanded(
          child: CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.verified_user_outlined,
                              size: 16,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.scanSummaryBadge,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.scanSummaryTitle,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.scanSummarySubtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SummaryMetricsGrid(
                        subscriptionsFound: subscriptionsFound,
                        totalMonthlyEmails: totalMonthlyEmails,
                        noiseScore: noiseScore,
                        noiseLevelText: noiseLevelText,
                        noiseColors: noiseColors,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        l10n.scanSummaryTopSendersHeading,
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                sliver: SliverList.builder(
                  itemCount: visibleTop.length,
                  itemBuilder: (context, index) {
                    final sender = visibleTop[index];
                    return _TopSenderSummaryRow(
                      rank: index + 1,
                      sender: sender,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Material(
          elevation: 3,
          color: scheme.surfaceContainerLow,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Semantics(
                button: true,
                label: l10n.scanSummaryReviewCta,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('scan_summary_review_button'),
                    onPressed: onReviewAndUnsubscribe,
                    icon: const Icon(Icons.cleaning_services_outlined),
                    label: Text(l10n.scanSummaryReviewCta),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryMetricsGrid extends StatelessWidget {
  const _SummaryMetricsGrid({
    required this.subscriptionsFound,
    required this.totalMonthlyEmails,
    required this.noiseScore,
    required this.noiseLevelText,
    required this.noiseColors,
  });

  final int subscriptionsFound;
  final double totalMonthlyEmails;
  final int noiseScore;
  final String noiseLevelText;
  final ({Color background, Color foreground}) noiseColors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final monthlyText = formatMonthlyRate(totalMonthlyEmails);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 420;
        final subsCard = _SummaryMetricCard(
          label: l10n.scanSummarySubscriptionsFound,
          value: subscriptionsFound.toString(),
          icon: Icons.mark_email_unread_outlined,
        );
        final monthlyCard = _SummaryMetricCard(
          label: l10n.scanSummaryMonthlyEmails,
          value: monthlyText,
          icon: Icons.calendar_month_outlined,
        );
        final noiseCard = _SummaryMetricCard(
          label: l10n.scanSummaryNoiseScore,
          value: '$noiseScore / 100',
          badgeText: noiseLevelText,
          badgeBackground: noiseColors.background,
          badgeForeground: noiseColors.foreground,
          icon: Icons.graphic_eq_outlined,
        );

        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: subsCard),
              const SizedBox(width: 10),
              Expanded(child: monthlyCard),
              const SizedBox(width: 10),
              Expanded(child: noiseCard),
            ],
          );
        }

        return Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: subsCard),
                const SizedBox(width: 10),
                Expanded(child: monthlyCard),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: noiseCard),
          ],
        );
      },
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    this.badgeText,
    this.badgeBackground,
    this.badgeForeground,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? badgeText;
  final Color? badgeBackground;
  final Color? badgeForeground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semanticSummary = badgeText == null
        ? '$label: $value'
        : '$label: $value, $badgeText';

    return Semantics(
      container: true,
      label: semanticSummary,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(icon, size: 18, color: scheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    value,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (badgeText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBackground,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badgeText!,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: badgeForeground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopSenderSummaryRow extends StatelessWidget {
  const _TopSenderSummaryRow({
    required this.rank,
    required this.sender,
  });

  final int rank;
  final SenderAnalysis sender;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = senderDisplayTitle(sender);
    final subtitle = senderSubtitle(sender);
    final rate = formatMonthlyRate(sender.emailsPerMonth);
    final category = localizedCategoryLabel(l10n, sender.effectiveCategory);
    final unsub = localizedUnsubscribeLabel(l10n, sender.unsubscribeMethod);

    final semanticsText =
        '#$rank $title, ${l10n.reviewSenderVolume(sender.messageCount)}, '
        '${l10n.reviewSenderFrequency(rate)}, $category, $unsub';

    return Semantics(
      container: true,
      label: semanticsText,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 5),
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$rank',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          _InfoPill(
                            text: l10n.reviewSenderVolume(sender.messageCount),
                            scheme: scheme,
                          ),
                          _InfoPill(
                            text: l10n.reviewSenderFrequency(rate),
                            scheme: scheme,
                          ),
                          _InfoPill(text: category, scheme: scheme),
                          _InfoPill(text: unsub, scheme: scheme),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.text,
    required this.scheme,
  });

  final String text;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: scheme.onSurface,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: textStyle),
    );
  }
}
