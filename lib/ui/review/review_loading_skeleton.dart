import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Accessible loading skeleton displayed while headers are analyzed locally.
class ReviewLoadingSkeleton extends StatelessWidget {
  /// Creates a [ReviewLoadingSkeleton].
  const ReviewLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.reviewLoadingLabel,
      child: ExcludeSemantics(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(l10n.reviewLoadingLabel, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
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
