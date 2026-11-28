import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../privacy/stored_data_report.dart';

/// "What is stored on this device", rendered from a live [StoredDataReport].
class StoredDataPanel extends StatelessWidget {
  /// Creates a [StoredDataPanel] for [report] (`null` while loading).
  const StoredDataPanel({required this.report, super.key});

  /// Report read from the stores, or `null` while it loads.
  final StoredDataReport? report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = report;
    final locale = Localizations.localeOf(context).toLanguageTag();

    String credentials() => switch (data?.credentialsStored) {
          true => l10n.storedDataCredentialsYes,
          false => l10n.storedDataCredentialsNo,
          null => l10n.storedDataUnknown,
        };
    String senders() => switch (data?.sendersStored) {
          final count? => NumberFormat.decimalPattern(locale).format(count),
          null => l10n.storedDataUnknown,
        };
    String lastScan() => switch (data?.lastScanAt) {
          final at? => DateFormat.yMMMd(locale).add_jm().format(at.toLocal()),
          null => l10n.storedDataNever,
        };
    String protection() => switch (data?.protectionMode) {
          StorageProtectionMode.savedProtected => l10n.storedDataProtected,
          StorageProtectionMode.memoryOnly => l10n.storedDataMemoryOnly,
          null => l10n.storedDataUnknown,
        };

    return Card(
      key: const Key('stored_data_panel'),
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.storedDataTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (data == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...<Widget>[
              _Row(
                rowKey: const Key('stored_data_credentials'),
                label: l10n.storedDataCredentials,
                value: credentials(),
              ),
              _Row(
                rowKey: const Key('stored_data_senders'),
                label: l10n.storedDataSenders,
                value: senders(),
              ),
              _Row(
                rowKey: const Key('stored_data_last_scan'),
                label: l10n.storedDataLastScan,
                value: lastScan(),
              ),
              _Row(
                rowKey: const Key('stored_data_protection'),
                label: l10n.storedDataProtection,
                value: protection(),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              l10n.storedDataFootnote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.rowKey, required this.label, required this.value});

  final Key rowKey;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: rowKey,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(value, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
