import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/onboarding_session.dart';
import '../../privacy/stored_data_report.dart';
import '../privacy/data_actions.dart';
import '../privacy/stored_data_panel.dart';
import 'privacy_screen.dart';

/// Settings: disconnect, wipe, privacy, about. There are no user accounts,
/// so there is no "Delete account" entry (the Privacy page says why).
class SettingsScreen extends StatefulWidget {
  /// Creates a [SettingsScreen].
  const SettingsScreen({
    required this.sessionController,
    required this.inspector,
    super.key,
  });

  /// Shared session that owns disconnect and wipe.
  final OnboardingSessionController sessionController;

  /// Reads what is stored on this device.
  final StoredDataInspector inspector;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  StoredDataReport? _report;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final report = await widget.inspector.inspect();
    if (mounted) {
      setState(() => _report = report);
    }
  }

  Future<void> _run(Future<bool> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _report = null;
    });
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final hasCredentials = _report?.credentialsStored ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              key: const Key('settings_list'),
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: StoredDataPanel(report: _report),
                ),
                ListTile(
                  key: const Key('settings_disconnect'),
                  leading: const Icon(Icons.link_off),
                  title: Text(l10n.settingsDisconnectTitle),
                  subtitle: Text(
                    hasCredentials
                        ? l10n.settingsDisconnectSubtitle
                        : l10n.settingsNoMailbox,
                  ),
                  enabled: hasCredentials && !_busy,
                  onTap: () => _run(
                    () => confirmAndDisconnectMailbox(
                      context,
                      widget.sessionController,
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('settings_wipe'),
                  leading:
                      Icon(Icons.delete_sweep_outlined, color: colors.error),
                  title: Text(l10n.settingsWipeTitle),
                  subtitle: Text(l10n.settingsWipeSubtitle),
                  enabled: !_busy,
                  onTap: () => _run(
                    () => confirmAndWipeAllLocalData(
                      context,
                      widget.sessionController,
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  key: const Key('settings_privacy'),
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(l10n.settingsPrivacyTitle),
                  subtitle: Text(l10n.settingsPrivacySubtitle),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PrivacyScreen(inspector: widget.inspector),
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('settings_about'),
                  leading: const Icon(Icons.info_outline),
                  title: Text(l10n.settingsAboutTitle(AppConfig.appName)),
                  subtitle: Text(
                    l10n.settingsVersion(
                      AppConfig.versionName,
                      AppConfig.buildNumber,
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('settings_licenses'),
                  leading: const Icon(Icons.description_outlined),
                  title: Text(l10n.settingsLicensesTitle),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: AppConfig.appName,
                    applicationVersion: l10n.settingsVersion(
                      AppConfig.versionName,
                      AppConfig.buildNumber,
                    ),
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
