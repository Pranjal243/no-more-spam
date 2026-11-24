import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/email_provider.dart';

/// Accessible loading skeleton displayed while headers are analyzed locally.
class ReviewLoadingSkeleton extends StatelessWidget {
  /// Creates a [ReviewLoadingSkeleton].
  const ReviewLoadingSkeleton({
    this.progress,
    this.onCancel,
    super.key,
  });

  /// Optional live IMAP header sync progress displayed above the skeleton.
  final HeaderSyncProgress? progress;

  /// Optional cancellation callback enabling a Cancel button while scanning.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeProgress = progress;

    double? indicatorValue;
    String? progressDetail;
    if (activeProgress != null) {
      final total = activeProgress.totalEstimated;
      if (total != null && total > 0) {
        indicatorValue = (activeProgress.fetchedCount / total).clamp(0.0, 1.0);
        progressDetail = l10n.reviewScanProgressLabel(
          activeProgress.fetchedCount,
          total,
        );
      } else {
        progressDetail = l10n.reviewScanProgressIndeterminate(
          activeProgress.fetchedCount,
        );
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Semantics(
          container: true,
          liveRegion: true,
          label: progressDetail ?? l10n.reviewLoadingLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.reviewLoadingLabel,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (onCancel != null) ...<Widget>[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      key: const Key('review_scan_cancel_button'),
                      onPressed: onCancel,
                      icon: const Icon(Icons.close, size: 18),
                      label: Text(l10n.reviewScanCancelButton),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                key: const Key('review_scan_progress_indicator'),
                value: indicatorValue,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              if (progressDetail != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  progressDetail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: _SkeletonMetricCard(scheme: scheme)),
                  const SizedBox(width: 8),
                  Expanded(child: _SkeletonMetricCard(scheme: scheme)),
                  const SizedBox(width: 8),
                  Expanded(child: _SkeletonMetricCard(scheme: scheme)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  _SkeletonBox(scheme: scheme, width: 72, height: 36),
                  const SizedBox(width: 8),
                  _SkeletonBox(scheme: scheme, width: 104, height: 36),
                  const SizedBox(width: 8),
                  _SkeletonBox(scheme: scheme, width: 96, height: 36),
                ],
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < 4; i++) ...<Widget>[
                _SkeletonSenderCard(scheme: scheme),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SkeletonMetricCard extends StatelessWidget {
  const _SkeletonMetricCard({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 84,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          _SkeletonBox(scheme: scheme, width: 64, height: 14),
          _SkeletonBox(scheme: scheme, width: 44, height: 24),
        ],
      ),
    );
  }
}

class _SkeletonSenderCard extends StatelessWidget {
  const _SkeletonSenderCard({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SkeletonBox(scheme: scheme, width: 180, height: 18),
          const SizedBox(height: 8),
          _SkeletonBox(scheme: scheme, width: 140, height: 14),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _SkeletonBox(scheme: scheme, width: 76, height: 28),
              const SizedBox(width: 8),
              _SkeletonBox(scheme: scheme, width: 76, height: 28),
              const SizedBox(width: 8),
              _SkeletonBox(scheme: scheme, width: 92, height: 28),
            ],
          ),
        ],
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  const _SkeletonBox({
    required this.scheme,
    required this.width,
    required this.height,
  });

  final ColorScheme scheme;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
