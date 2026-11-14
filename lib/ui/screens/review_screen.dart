import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Placeholder screen for the Review workflow (Step 4+).
class ReviewScreen extends StatelessWidget {
  /// Creates a [ReviewScreen].
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.mark_email_read_outlined,
                size: 48,
                color: theme.colorScheme.primary,
                semanticLabel: l10n.reviewPlaceholderTitle,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.reviewPlaceholderTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.reviewPlaceholderBody,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
