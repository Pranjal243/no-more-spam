import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'sync_state_repository.dart';

/// Clears stored credentials the first time the app runs after an install.
///
/// iOS keeps Keychain items after an app is deleted, so without this a
/// reinstalled app would still hold the old email address and app password.
/// The app's data directory, however, is always removed on uninstall, so an
/// empty marker file there tells a reinstall apart from a normal launch.
///
/// The marker holds no data. It is written before the credentials are
/// cleared, so a failure can never cause the credentials to be cleared on
/// every launch.
final class ReinstallCredentialReset {
  /// Creates a [ReinstallCredentialReset].
  ReinstallCredentialReset({
    required CredentialStore credentialStore,
    Future<Directory> Function()? directoryProvider,
  })  : _credentialStore = credentialStore,
        _directoryProvider =
            directoryProvider ?? getApplicationSupportDirectory;

  /// Name of the empty marker file in the app's data directory.
  static const String markerFileName = '.offlist_installed';

  final CredentialStore _credentialStore;
  final Future<Directory> Function() _directoryProvider;

  /// Returns `true` when credentials were cleared (first run after install).
  Future<bool> run() async {
    final File marker;
    try {
      final directory = await _directoryProvider();
      marker = File('${directory.path}/$markerFileName');
      if (await marker.exists()) {
        return false;
      }
      await marker.create(recursive: true);
    } on Object {
      // Without a working data directory, do nothing rather than risk
      // clearing credentials on every launch.
      return false;
    }
    try {
      await _credentialStore.clearAll();
    } on Object {
      return false;
    }
    return true;
  }
}
