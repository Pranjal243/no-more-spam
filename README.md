# Off My List

[![CI](https://github.com/Pranjal243/no-more-spam/actions/workflows/ci.yml/badge.svg)](https://github.com/Pranjal243/no-more-spam/actions/workflows/ci.yml)

> "Off My List" and the app ID `com.offlist.app` are placeholders until the final name and ID are decided.

Privacy-first, 100% on-device Android and iOS app (Flutter/Dart) for scanning email headers over read-only IMAP, grouping recurring senders, unsubscribing cleanly, and following curated account-deletion guides.

## Privacy Guarantees

- **100% on-device:** Zero backend storage of emails, headers, addresses, or credentials.
- **Read-only IMAP:** Opens folders with `EXAMINE` and fetches headers with `BODY.PEEK`.
- **Zero trackers or external AI:** No analytics, ads, crash-reporting SDKs, or cloud AI APIs.

## Try the app

**Android (debug APK from CI):**

1. Open the repository's [Actions tab](https://github.com/Pranjal243/no-more-spam/actions/workflows/ci.yml) and pick the latest green run for the branch you want.
2. Under **Artifacts**, download `inboxreset-debug-apk` (kept for 14 days) and unzip it to get `app-debug.apk`.
3. Install it on a device with USB debugging on (`adb install -r app-debug.apk`) or drag it onto a running emulator.

**iOS (simulator, macOS with Xcode):**

```bash
flutter pub get
open -a Simulator
flutter run   # pick the booted simulator
```

**Connecting a mailbox:** the app signs in with a provider *app password* (Gmail, Yahoo or iCloud), never your main password. The in-app guide walks you through creating one; you can revoke it from your provider's security page at any time. Everything stays on the device.

Debug builds are unsigned development builds; they are not the store release.

## Toolchain

Flutter **3.50.1** (stable) with Dart **3.14.0**. The version is pinned in `pubspec.yaml` and CI reads it from there.

## Local Verification

```bash
flutter pub get
find lib test -type f -name '*.dart' ! -path 'lib/l10n/app_localizations*.dart' -print0 | xargs -0 dart format --output=none --set-exit-if-changed
flutter analyze
flutter test --coverage
flutter build apk --debug
```

See `PROJECT_CONTEXT.md` for architecture, privacy rules, CI job explanations, and the decisions log.
