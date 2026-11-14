import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'providers/provider_registry.dart';
import 'ui/shell/app_shell.dart';

/// Root widget for InboxReset.
class InboxResetApp extends StatelessWidget {
  /// Creates [InboxResetApp] with an optional [providerRegistry] override.
  InboxResetApp({
    ProviderRegistry? providerRegistry,
    super.key,
  }) : providerRegistry = providerRegistry ?? ProviderRegistry.withDefaults();

  /// Active registry of email providers for this app instance.
  final ProviderRegistry providerRegistry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const AppShell(),
    );
  }
}
