import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../onboarding/onboarding_session.dart';

Future<bool> _confirm(
  BuildContext context, {
  required Key key,
  required String title,
  required String body,
  required String action,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: key,
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        TextButton(
          key: Key('${(key as ValueKey<String>).value}_cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.dialogCancel),
        ),
        FilledButton(
          key: Key('${key.value}_confirm'),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: colors.error,
                  foregroundColor: colors.onError,
                )
              : null,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks for confirmation, then wipes all local data through [session] and
/// shows the outcome. Returns `true` when the wipe ran without errors.
Future<bool> confirmAndWipeAllLocalData(
  BuildContext context,
  OnboardingSessionController session,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await _confirm(
    context,
    key: const ValueKey<String>('wipe_confirm_dialog'),
    title: l10n.wipeConfirmTitle,
    body: l10n.wipeConfirmBody,
    action: l10n.wipeConfirmAction,
    destructive: true,
  );
  if (!confirmed || !context.mounted) {
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  var ok = true;
  try {
    await session.wipeAll();
  } on Object {
    ok = false;
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        ok ? l10n.finishWipeSuccessMessage : l10n.wipeFailedMessage,
      ),
    ),
  );
  return ok;
}

/// Asks for confirmation, then removes the stored credentials only.
/// Returns `true` when the credentials were removed.
Future<bool> confirmAndDisconnectMailbox(
  BuildContext context,
  OnboardingSessionController session,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await _confirm(
    context,
    key: const ValueKey<String>('disconnect_confirm_dialog'),
    title: l10n.disconnectConfirmTitle,
    body: l10n.disconnectConfirmBody,
    action: l10n.disconnectConfirmAction,
  );
  if (!confirmed || !context.mounted) {
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  try {
    await session.disconnect();
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.wipeFailedMessage)));
    return false;
  }
  messenger.showSnackBar(SnackBar(content: Text(l10n.disconnectDoneMessage)));
  return true;
}
