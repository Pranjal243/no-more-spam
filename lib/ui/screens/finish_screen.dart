import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Placeholder screen for the Finish & Clean-up workflow.
class FinishScreen extends StatelessWidget {
  /// Creates a [FinishScreen].
  const FinishScreen({super.key});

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
                Icons.cleaning_services_outlined,
                size: 48,
                color: theme.colorScheme.primary,
                semanticLabel: l10n.finishPlaceholderTitle,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.finishPlaceholderTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.finishPlaceholderBody,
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
