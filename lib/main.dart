import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/reinstall_credential_reset.dart';
import 'data/secure_credential_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_bundledDataLicenses);
  // iOS keeps Keychain items after uninstall: clear them on the first run
  // after an install so uninstalling really removes everything.
  await ReinstallCredentialReset(credentialStore: SecureCredentialStore())
      .run();
  runApp(InboxResetApp());
}

/// Licenses of data files bundled as assets (not Dart packages).
Stream<LicenseEntry> _bundledDataLicenses() async* {
  yield const LicenseEntryWithLineBreaks(
    <String>['Public Suffix List'],
    'The Public Suffix List (https://publicsuffix.org/) is bundled with this '
    'app.\n\n'
    'This Source Code Form is subject to the terms of the Mozilla Public '
    'License, v. 2.0. If a copy of the MPL was not distributed with this '
    'file, You can obtain one at https://mozilla.org/MPL/2.0/.',
  );
}
