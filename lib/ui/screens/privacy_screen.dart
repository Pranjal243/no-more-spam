import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../l10n/app_localizations.dart';
import '../../privacy/stored_data_report.dart';
import '../privacy/stored_data_panel.dart';

/// Plain-language privacy page. Mirrors `docs/privacy-policy.md`; every
/// statement is based on what the code does.
class PrivacyScreen extends StatefulWidget {
  /// Creates a [PrivacyScreen].
  const PrivacyScreen({this.inspector, super.key});

  /// Source of the live "What is stored on this device" panel.
  final StoredDataInspector? inspector;

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  StoredDataReport? _report;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final report = await widget.inspector?.inspect();
    if (mounted && report != null) {
      setState(() => _report = report);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sections = <(String, String)>[
      (l10n.privacyReadsTitle, l10n.privacyReadsBody),
      (l10n.privacyMemoryTitle, l10n.privacyMemoryBody),
      (l10n.privacyStoredTitle, l10n.privacyStoredBody),
      (l10n.privacyBackupsTitle, l10n.privacyBackupsBody),
      (l10n.privacyNetworkTitle, l10n.privacyNetworkBody),
      (l10n.privacyNeverTitle, l10n.privacyNeverBody),
      (l10n.privacyPaymentsTitle, l10n.privacyPaymentsBody),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              key: const Key('privacy_page'),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: <Widget>[
                Text(
                  l10n.privacyIntro(AppConfig.appName),
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.privacyNoAccounts,
                  key: const Key('privacy_no_accounts'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (widget.inspector != null) ...<Widget>[
                  const SizedBox(height: 16),
                  StoredDataPanel(report: _report),
                ],
                for (final (title, body) in sections) ...<Widget>[
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(height: 6),
                  Text(body, style: theme.textTheme.bodyMedium),
                ],
                const SizedBox(height: 24),
                Text(
                  l10n.privacyContact,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
