import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Placeholder screen for the Connect workflow (Step 2+).
class ConnectScreen extends StatelessWidget {
  /// Creates a [ConnectScreen].
  const ConnectScreen({super.key});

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
                Icons.lock_outline,
                size: 48,
                color: theme.colorScheme.primary,
                semanticLabel: l10n.privacyBadgeLabel,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.connectPlaceholderTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.connectPlaceholderBody,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.privacyBadgeLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
