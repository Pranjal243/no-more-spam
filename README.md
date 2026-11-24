# Off My List

[![CI](https://github.com/OWNER/inbox_reset/actions/workflows/ci.yml/badge.svg)](https://github.com/OWNER/inbox_reset/actions/workflows/ci.yml)

> Replace `OWNER/inbox_reset` in the badge URL above with your GitHub repository slug after pushing.

Privacy-first, 100% on-device Android and iOS app (Flutter/Dart) for scanning email headers over read-only IMAP, grouping recurring senders, unsubscribing cleanly, and following curated account-deletion guides.

## Privacy Guarantees

- **100% on-device:** Zero backend storage of emails, headers, addresses, or credentials.
- **Read-only IMAP:** Opens folders with `EXAMINE` and fetches headers with `BODY.PEEK`.
- **Zero trackers or external AI:** No analytics, ads, crash-reporting SDKs, or cloud AI APIs.

## Local Verification

```bash
flutter pub get
find lib test -type f -name '*.dart' ! -path 'lib/l10n/app_localizations*.dart' -print0 | xargs -0 dart format --output=none --set-exit-if-changed
flutter analyze
flutter test --coverage
flutter build apk --debug
```

See `PROJECT_CONTEXT.md` for architecture, privacy rules, CI job explanations, and the decisions log.
