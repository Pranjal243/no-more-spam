# Off My List — Project Context

## Product Summary
Off My List is a privacy-first iOS and Android app (Flutter/Dart) that connects directly from the user's device to their mailbox over read-only IMAP using an app password, scans message headers locally, groups senders into categories, surfaces noise metrics and still-receiving alerts, lets users keep 1–2 favorites and unsubscribe from the rest (RFC 8058 one-click, HTTPS, or mailto), and provides curated step-by-step account-deletion guides for services they leave. Initial provider presets cover Gmail, Yahoo, and iCloud, with a pluggable provider interface for future providers.

## Non-Negotiable Privacy Rules
1. **100% On-Device:** No backend ever receives or stores email content, headers, addresses, or credentials. Only network calls are to the user's IMAP server, user-chosen unsubscribe URLs, and a static JSON host for guide data (with zero user data in those requests).
2. **Strictly Read-Only Mailbox Access:** Open folders with `EXAMINE`, fetch with `BODY.PEEK`, never mark mail as read, and never delete, move, append, or send messages.
3. **Zero External AI APIs:** Never send email data to any AI API. Intelligence is local header heuristics (plus optional device-local AI if supported).
4. **Headers Only:** Fetch `From`, `Subject`, `Date`, `List-Unsubscribe`, `List-Unsubscribe-Post`, `List-Id`, and `Precedence`. Fetch message bodies only on explicit user request as an unsubscribe-link fallback.
5. **Minimal Local Persistence:** Credentials live exclusively in hardware-backed secure storage (`flutter_secure_storage`, iOS Keychain / Android Keystore) and are never logged. Persist only sync state (`UIDVALIDITY`, `lastSyncedUid`) and per-sender aggregates—never subjects or bodies.
6. **Zero Trackers:** No analytics, attribution, crash-reporting SDKs, or ads in the app.
7. **Finish & Clean-Up Flow:** Guide users to revoke the provider app password, wipe local app data, and delete any account created with this app.

## Architecture
- **Framework:** Flutter / Dart single codebase targeting iOS (prioritized for polish and TestFlight) and Android.
- **Core Modules (`lib/`):**
  - `lib/core/`: Domain models (`MessageHeader`, `ProviderCapabilities`, `ProviderCredentials`, `SyncState`, `UnsubscribeMethod`), typed errors, and Material 3 light/dark `AppTheme`.
  - `lib/providers/`: `EmailProvider` contract, `ProviderPreset` definitions (`imap.gmail.com`, `imap.mail.yahoo.com`, `imap.mail.me.com`, port 993 TLS), `ProviderRegistry`, and extensible stubs.
  - `lib/analysis/`: Isolate-backed local analysis engine (`InboxAnalysisEngine`), RFC 2047/2919/8058 header parsers, `RuleBasedHeaderAnalyzer`, Noise Score & top-10 ranking, `SenderCategory`, and an off-by-default `OnDeviceAiAdapter`.
  - `lib/onboarding/`: Data-driven provider setup guides (`assets/guides/provider_guides.json`), strict schema validator, zero-identifier remote refresh, domain matcher, `(guideId, stepIndex)` progress store, in-app browser launcher, and IMAP connection tester.
  - `lib/data/`: Repository contracts (`SyncStateRepository`, `CredentialStore`, `SecureCredentialStore`, `FileLocalDataStore`).
  - `lib/ui/`: Accessible Material 3 UI (`Connect` tab with `ProviderTilesScreen` and `GuideWizardScreen`, `Review` tab with `ScanSummaryScreen`, `ReviewLoadingSkeleton`, `ReviewDashboardController`, and `ReviewScreen`, and `Finish` tab with `FinishCleanupTile`) and ARB localization (`lib/l10n/`).
- **Packages in Use:** `enough_mail` for read-only IMAP/MIME parsing, `flutter_secure_storage` for hardware-backed credentials, `url_launcher` for in-app browser tabs, and `path_provider` for app-private storage (StoreKit / Google Play Billing IAPs deferred to Step 9).

## Progress Table (Steps 1–11)

Last reviewed: 2026-11-28 (Step 8 branch `feat/step8-finish-privacy`). Step numbering follows the owner's handover plan.

| Step | Scope | Status | Real state in the repo |
| --- | --- | --- | --- |
| 1 | Scaffold & architecture | Done | Domain models, `EmailProvider` presets/registry, M3 theme, ARB l10n, CI with privacy guard and gitleaks. |
| 2 | Read-only IMAP module & secure storage | Done | `ImapReaderService` (`EXAMINE` + `BODY.PEEK`, UIDVALIDITY/retry, cancellation, batched `UID FETCH`), `SecureCredentialStore`, `FileLocalDataStore` (sync state + per-sender aggregates only). |
| 3 | Guided setup wizard & finish/clean-up | Done | Data-driven Gmail/Yahoo/iCloud guides, email validation and domain-mismatch hint, "Signing in as" with Edit, clearer `AuthFailed` copy, Finish screen that wipes credentials and local data. Verified on the iOS simulator with a real Gmail account. |
| 4 | Local analysis engine | Done | Isolate-based grouping (`List-Id` + domain), RFC 2047/8058 parsing, deterministic categories, Noise Score. The debug-only scan inspector was removed when the integrated scan flow landed (`251d423`). |
| 5 | Free Scan Summary & Review dashboard | Done (in review) | Scan Summary, Review dashboard (tabs, search, sort, editable category), per-sender Still receiving / Delete my account placeholders, per-category Keep 1–2 + bulk-select with sticky counts (selection in memory only), credential-gated scan with progress/Cancel and localized no-results/offline/expired/no-mailbox/load-failed states. Incremental IMAP sync from the saved checkpoint (merge into saved aggregates; full re-scan after UIDVALIDITY change or a new connection). Phone-sized header, no overflow up to 200% text, WCAG AA contrast and 48dp tap targets tested in light and dark. "Wipe local data" now really deletes saved aggregates. |
| 6 | Unsubscribe execution & still-receiving | Done (in review) | Storage audit first: unsubscribe URLs and per-recipient sender addresses are no longer stored (method + host / domain only; existing files migrated), data is kept out of iOS backups and Android backup/device transfer, and is saved only when iOS confirms protection (else memory-only for the session). Execution: confirmation sheet, fresh headers per sender over read-only IMAP, RFC 8058 one-click (HTTPS, ≤3 redirects, no cookies or identifying headers), otherwise in-app browser link or prefilled email, per-sender status (Pending / Requested / Opened / Needs attention / Still receiving) stored locally, Still receiving view with Scan again. |
| 7 | Account-deletion guides & guide site | Done (in review) | 25 platform guides (`assets/guides/deletion-guides.json` + JSON Schema + validator), all `verified: false`; official URLs only for the 4 pages confirmed live (Spotify, Facebook, Pinterest, Airbnb), others "Contact support" with a note. Senders match on their registrable domain via the bundled Public Suffix List (no substring matching; look-alikes never match). Delete-account panel with Not-yet-verified label, steps, warnings, official page, Report outdated; fallback with general steps, GDPR/DPDP erasure request template and Suggest a guide (domain only). Same zero-identity remote refresh as Step 3, schema-validated. Static site generator (verified guides only), Pages workflow (manual), weekly lychee link check. |
| 8 | Finish, clean-up, privacy page & store disclosures | Done (in review) | Finish screen summary from stored aggregates (unsubscribed/requested, still receiving, deletion guides opened), privacy message with the app name from `AppConfig`, confirmed wipe. Settings (gear in the app bar): live "What is stored on this device" panel, Disconnect mailbox (credentials only), Wipe all local data, Privacy page, About + licenses. `docs/privacy-policy.md` and `docs/store-disclosures.md` (drafts) written from a code audit. Audit fixes: Keychain cleared on first run after a (re)install, unused body-fetch code removed, wizard progress memory-only when protection is unavailable, provider guides must use TLS, INTERNET permission added for Android release builds. |
| 9 | In-app purchases | Not started | Pricing shape recorded in D-003; no billing code. |
| 10 | Hardening | Not started | Release signing, store-readiness and a full accessibility pass pending. |
| 11 | Launch assets | Not started | Landing page, store listings, screenshots, demo script (D-007). |

## Open Items
- **Final app name & bundle ID (owner decision):** "Off My List" and `com.offlist.app` (iOS `PRODUCT_BUNDLE_IDENTIFIER`, Android `applicationId`/`namespace`) are placeholders. Decide the final name and ID **before any TestFlight or Play upload**; the ID becomes permanent at first store upload. The Dart package name stays `inbox_reset` unless decided otherwise.
- **Guides to verify:** Re-check the live app-password URLs and steps in `assets/guides/provider_guides.json` (Gmail `myaccount.google.com/apppasswords`, Yahoo `login.yahoo.com/myaccount/security/`, Apple `account.apple.com`; all `lastVerified: 2026-11-01`). Author and verify `assets/guides/deletion-guides.json` in Step 7.
- **Store accounts to create:** Apple Developer Program (App Store Connect, TestFlight, StoreKit) and Google Play Console (Play Billing) before Steps 9–10.
- **AI Studio web scaffolding:** removed on 2026-11-24 (`package.json`, `vite.config.ts`, `tsconfig.json`, `index.html`, `metadata.json`, `src/`). Full-history gitleaks scan found no leaks; the only committed `.env.example` held template placeholders.
- **Step 5 follow-ups (owner to decide):** each sender card is tall on phones (~430px, five actions); the 1–2 keep limit is a recommendation, not enforced; the first full scan covers the last 30 days (`ImapReaderService.defaultSinceDays`), and incremental syncs extend history from there.
- **On-device AI hook:** `OnDeviceAiAdapter` exists but is disabled by default with no implementation. Any future implementation must run fully on-device (Rule 3).
- **Step 6 follow-ups (owner to decide):** Still receiving flags any mail dated after the request (no grace period; senders may legally take days to process a request); the free-tier cap hook (`UnsubscribeQuota`) is unlimited until Step 9; the one-click client allows plain HTTP to loopback only behind a `@visibleForTesting` switch used by its tests.
- **Deletion guides to verify:** all 25 entries in `tool/verification_checklist.md` (21 have no confirmed official URL yet). GitHub Pages must be enabled (source: GitHub Actions) before running the guide-site workflow.
- **Step numbering:** an earlier revision of this table (from `251d423`) used a different Steps 6–11 order (still-receiving as Step 6, unsubscribe as Step 8, no privacy-docs step). The table above follows the owner's plan; the Decisions Log below still uses some of the older step references.
- **Step 8 follow-ups (owner to decide):** privacy policy needs a public URL before store submission (for example on the guide site); every **NEEDS HUMAN REVIEW** item in `docs/store-disclosures.md`; whether the app's Privacy page should link to the hosted policy once it exists. The Finish message mentions Pro, but no purchase code exists yet (Step 9).
- **Dependabot:** PR #5 (setup-java 4 → 6) is open; checkout, upload-artifact, gitleaks-action and flutter_lints bumps exist as branches.

## Local Data & Storage Privacy

What the app stores on the device (since Step 6):

| Where | Fields |
| --- | --- |
| `inbox_reset_state.json`, `syncStates` | provider id, account id (empty), folder, UIDVALIDITY, last synced UID, last synced time |
| `inbox_reset_state.json`, `senderAggregates` | sender address (domain only when the local part is per-recipient, except at consumer mail domains), display name, grouping key, domain, List-Id, message count, first/last seen, emails per month, has-unsubscribe flags, unsubscribe method, unsubscribe **host** only, category, confidence, user category, unsubscribe record (status, request time, method, reason code, HTTP status) |
| `inbox_reset_state.json`, `senderAggregates` (Step 8) | `deletionGuideOpenedAt`: time the Delete-account panel was opened for the sender (Finish summary) |
| `inbox_reset_wizard_progress.json` | provider guide id, step number (memory-only when device protection is unavailable, since Step 8) |
| `.offlist_installed` | empty install marker; its absence means a fresh install, so leftover Keychain credentials are cleared (Step 8) |
| Keychain (`first_unlock_this_device`) / Android Keystore | email, app password, host, port |

Never stored: subjects, bodies, full unsubscribe URLs or mailto addresses (fetched fresh per unsubscribe and kept in memory only for that action), per-recipient sender addresses.

- **iOS:** the app-support directory and its files are excluded from backups (`NSURLIsExcludedFromBackupKey`) and set to `NSFileProtectionCompleteUntilFirstUserAuthentication` (`AppDelegate.swift`, channel `com.offlist.app/local_file_protection`). Sender data is written only if iOS confirms both and a device passcode is set; otherwise the app runs in **memory-only mode** (results for the session, nothing written, notice: "Set a device passcode so results can be saved between launches").
- **Android:** `allowBackup="false"` plus `data_extraction_rules.xml` excluding every domain from cloud backup and device-to-device transfer.
- **Simulator:** it has no passcode, so the app is memory-only there. A debug build may persist with `flutter run --dart-define=OFFLIST_SIMULATOR_STORAGE_OVERRIDE=true` (ignored on devices and in release builds).

### Verifying protection on a physical iPhone
1. With a passcode set: install a debug build (`flutter run -d <iPhone>`), connect a test mailbox and scan. No memory-only notice should appear; results are still there after force-quitting and reopening the app.
2. Remove the passcode (Settings > Face ID & Passcode > Turn Passcode Off), relaunch the app and scan again: the memory-only notice appears and results are gone after the next relaunch.
3. In Xcode: Window > Devices and Simulators > the iPhone > the app > Download Container. In the container, `Library/Application Support/inbox_reset_state.json` exists only after step 1, contains no `://` and no subjects. To confirm backup exclusion on the device itself, run the app from Xcode and, paused in the debugger, evaluate `po try! URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support").resourceValues(forKeys: [.isExcludedFromBackupKey])`, then `po try! FileManager.default.attributesOfItem(atPath: NSHomeDirectory() + "/Library/Application Support")[.protectionKey]`. Expect `true` and `NSFileProtectionCompleteUntilFirstUserAuthentication`.
4. Optional: make an encrypted Finder/iTunes backup and check that the app's Application Support files are not in it (for example with a backup browser).

### Test data hygiene
- Fixtures, tests and screenshots use the fake mailbox only (`*.example` domains). Never commit real mailbox data.
- To wipe local test data on the simulator: in the app, Settings > "Wipe all local data" (or Finish > "Wipe local credentials & data"); or remove the app with `xcrun simctl uninstall booted com.offlist.app` (deletes its container, including any data file). A full reset is `xcrun simctl erase <device-id>` (all apps and data on that simulator).

## Account-Deletion Guides (Step 7)

- **Data:** `assets/guides/deletion-guides.json`, schema in `assets/guides/deletion-guides.schema.json` (draft 2020-12). `DeletionGuideCatalog.fromJsonString` (`lib/deletion/deletion_guide.dart`) enforces the schema plus rules JSON Schema can't express: every domain is a registrable domain (Public Suffix List), `officialUrl` is HTTPS on one of the guide's own domains, slugs and domains are unique, and an entry without `officialUrl` must be "Contact support" with a note.
- **URL status (checked live 2026-11-28):** confirmed official pages for Spotify, Facebook, Pinterest and Airbnb only. All other entries have `officialUrl: null` (bot-blocked, login-walled, 404 or wrong page when checked), "Contact support" and general steps. **Every entry is `verified: false` until checked by hand.**
- **Matching:** `DeletionGuideMatcher` reduces the sender host to its registrable domain with the bundled Public Suffix List (`assets/psl/public_suffix_list.dat`, publicsuffix.org, MPL-2.0) and compares exactly; no substring matching. To refresh the list: `curl -sSfL -o assets/psl/public_suffix_list.dat https://publicsuffix.org/list/public_suffix_list.dat`, then run the tests.
- **Remote refresh:** `loadValidatedGuideJson` (shared with the setup guides) loads the bundled copy and, if a static HTTPS URL is configured, refreshes it with a zero-identity GET (no cookies, no user agent, no query, no redirects); data failing validation is rejected. No remote host is configured yet.
- **App:** the Delete my account buttons open the Delete-account panel. Report outdated / Suggest a guide open prefilled GitHub issues carrying only the guide slug or the registrable domain.
- **Verifying an entry:** follow `tool/verification_checklist.md`, edit the JSON (`"verified": true`, `"lastVerified"`), then `dart run tool/build_verification_checklist.dart` (a test fails if the checklist is stale).
- **Guide site:** `dart run tool/build_guide_site.dart --out site --base-url https://<owner>.github.io/no-more-spam/` writes pages for verified guides only, plus index, sitemap.xml and robots.txt (no scripts, cookies or trackers). `.github/workflows/guide-site.yml` deploys it to GitHub Pages and runs only when started by hand (enable Pages with source "GitHub Actions" first). `.github/workflows/guide-link-check.yml` checks the guide links weekly with lychee (403/429 accepted because help centres block bots).

## Finish, Settings & Privacy (Step 8)

- **One source for the app name:** `AppConfig.appName` (`lib/core/app_config.dart`). Localised strings take it as an `{appName}` placeholder; a test fails if any ARB value hard-codes it. `AppConfig.versionName`/`buildNumber` must match `pubspec.yaml` (tested).
- **Wipe all local data** (`OnboardingSessionController.wipeAll`): Keychain/Keystore credentials, the sender data file (sync checkpoints + aggregates) and wizard progress. Every step runs even if one fails. Guides are bundled and kept in memory only and the app has no preferences file, so nothing else is on disk. `test/data/wipe_completeness_test.dart` checks the real stores in a temp directory: only the empty install marker remains.
- **Disconnect mailbox** (`disconnect`): credentials only; scan results stay.
- **What is stored on this device:** `StoredDataInspector` reads the live stores (credentials present, sender count, last scan from the sync checkpoint, memory-only vs saved). Unreadable stores show "Couldn't read", never zero.
- **Privacy page:** in-app (`privacy*` strings) and `docs/privacy-policy.md`. Keep them, `docs/store-disclosures.md` and this file in step whenever a network call, SDK, purchase code or stored field changes.
- **Headers only:** `test/providers/headers_only_test.dart` fails if app code fetches message bodies.

## Continuous Integration (GitHub Actions)

CI runs automatically on every `push` (all branches), every `pull_request`, and manual `workflow_dispatch` via `.github/workflows/ci.yml`. Concurrency cancels superseded runs per git ref.

### How to Read CI Results
- **`format`, `analyze`, `test`, `android-apk` (`ubuntu-latest`):** independent jobs, so one failure never hides another.
  - `format`: `dart format` check, excluding generated `lib/l10n/app_localizations*.dart`. If it fails, run the format command locally without `--output=none --set-exit-if-changed`.
  - `analyze`: `flutter analyze` (infos are fatal).
  - `test`: `flutter test --coverage`; download `coverage-lcov` from the run's **Artifacts** panel. Every test has a 30 s timeout (`test/flutter_test_config.dart`, `dart_test.yaml`), so a hang fails fast.
  - `android-apk`: `flutter build apk --debug`; uploads `inboxreset-debug-apk` (14-day retention).
- **Toolchain:** Flutter 3.50.1 stable (Dart 3.14.0), pinned in `pubspec.yaml`; CI reads it from there.
- **`privacy-guard` (`ubuntu-latest`):**
  - Enforces non-negotiable privacy rules before code merges. Failures print `::error::BROKEN PRIVACY RULE (...)` naming the exact rule violated:
    1. Forbidden analytics, ads, crash-reporting, or AI SDKs in `pubspec.yaml` / `pubspec.lock`.
    2. Forbidden Gemini API key env var or Gemini API endpoint (`generativelanguage[.]googleapis[.]com`) strings anywhere in the repo (excluding `.git`, `build`, `node_modules`).
    3. `android/app/src/main/AndroidManifest.xml` missing `android:allowBackup="false"`.
    4. Any Android manifest setting `android:usesCleartextTraffic="true"`.
- **`secrets-scan` (`ubuntu-latest`):**
  - Runs `gitleaks/gitleaks-action@v2` across full git history (`fetch-depth: 0`). Any failure means a potential secret or credential was committed and must be rotated and purged from git history.
- **`ios-build` (`macos-latest`):**
  - Runs **only** on pushes to `main` and manual `workflow_dispatch` to conserve macOS runner minutes. Runs `flutter pub get` and `flutter build ios --no-codesign`.

### Exact Local Commands for Each CI Check
1. **Install dependencies:**
   `flutter pub get`
2. **Formatting check (matches CI exclusion):**
   `find lib test -type f -name '*.dart' ! -path 'lib/l10n/app_localizations*.dart' -print0 | xargs -0 dart format --output=none --set-exit-if-changed`
3. **Static analysis:**
   `flutter analyze`
4. **Tests & coverage:**
   `flutter test --coverage`
5. **Android debug build:**
   `flutter build apk --debug`
6. **Privacy guard checks:**
   - SDK check: `grep -niE '(^|[^a-zA-Z0-9_])(firebase_analytics|google_mobile_ads|sentry(_[a-z0-9_]+)?|(firebase_)?crashlytics|google_generative_ai|firebase_ai|mixpanel(_[a-z0-9_]+)?|amplitude(_[a-z0-9_]+)?|posthog(_[a-z0-9_]+)?|appsflyer(_[a-z0-9_]+)?|adjust(_[a-z0-9_]+)?)([^a-zA-Z0-9_]|$)' pubspec.yaml`
   - Gemini string check: `grep -rnE --exclude-dir=.git --exclude-dir=build --exclude-dir=node_modules "GEMINI_""API_KEY|generativelanguage""\.googleapis\.com" .`
   - Android backup check: `grep -E 'android:allowBackup="false"' android/app/src/main/AndroidManifest.xml`
   - Android cleartext check: `grep -rnE 'android:usesCleartextTraffic\s*=\s*"true"' android/`
7. **Secrets scan (if `gitleaks` is installed locally):**
   `gitleaks git --log-opts="--all" --redact .` (full history; last run 2026-11-24: 47 commits, no leaks)
8. **iOS no-codesign build (macOS with Xcode):**
   `flutter build ios --no-codesign`

---

## Decisions Log

### Pre-Build Strategic & Product Decisions (Change Request)
- **D-001 (Differentiation):** Differentiate on multi-provider support (Gmail, Yahoo, iCloud), curated account-deletion guides, still-receiving alerts, and 100% on-device privacy. Keep deletion guides and still-receiving alerts prominent in the UI.
- **D-002 (Value Moment & Paywall Trigger):** Step 5 (Review) includes a free post-scan summary screen (subscriptions found, estimated emails/month, noise score, top senders). The paywall appears only when the user tries to exceed free limits.
- **D-003 (Pricing Shape & Config):** Yearly Pro is the highlighted default, Monthly is secondary, alongside a one-time 7-day Cleanup Pass and Lifetime. Store prices dynamically via store APIs; centralize all limits, pass duration, and paywall triggers in one config file (Step 9).
- **D-004 (Verified Guides & SEO Site):** Add `verified`, `slug`, and `description` fields to `assets/guides/deletion-guides.json` (Step 7). Generate a separate static website in CI publishing only verified guides with `HowTo` structured markup, `lastVerified`, `Report outdated` link, and store links—zero cookies/trackers (cookieless analytics on site only, never in app).
- **D-005 (Zero In-App Telemetry):** Never add ads, attribution, or analytics SDKs to the app. Measurement relies on store consoles and the separate static site; keep the CI privacy guard.
- **D-006 (iOS-First Polish):** Prioritize iOS polish and TestFlight pipeline in Step 10 while ensuring Android works and ships.
- **D-007 (Launch Readiness — Step 11):** Add Step 11 for a static landing page (website-only third-party waitlist form, "coming soon" pricing teaser taking no payment), privacy policy page, store listing text, screenshots checklist, and short demo video script.
- **D-008 (Optional Share Card):** Allow an optional, user-initiated native share card in Step 5 displaying only aggregate counts (e.g., "214 subscriptions found") with zero sender names, domains, or email data.

### Step 1 — Project Scaffold & Architecture
- **S1-001 (L10n Generation Mode):** Configured `l10n.yaml` with `synthetic-package: false` and `nullable-getter: false` (generating `lib/l10n/app_localizations.dart`) for compatibility across Flutter 3.24–3.32+ without relying on the deprecated `flutter_gen` synthetic package.
- **S1-002 (Privacy-Safe `toString()` Redaction):** `MessageHeader.toString()` redacts `fromAddress` and `subject`, and `ProviderCredentials.toString()` returns `ProviderCredentials(***)` so accidental debug prints cannot leak PII or secrets.
- **S1-003 (Registry Pattern):** Implemented `ProviderRegistry` with `withDefaults()` pre-registering Gmail, Yahoo, iCloud, and future stubs (`OutlookProviderStub`, `CustomImapProviderStub`, `JmapProviderStub`) so new providers plug in without touching `lib/analysis/` or `lib/ui/`.
- **S1-004 (Strict Lint & Formatting):** Enabled `strict-casts`, `strict-inference`, `strict-raw-types`, `public_member_api_docs`, and `page_width: 80` in `analysis_options.yaml` plus `.editorconfig`.

### CI Setup — GitHub Actions & Dependabot
- **CI-001 (Exact Flutter Pin):** Pinned `environment.flutter: "3.47.9"` (Dart `3.13.7`) in `pubspec.yaml` because `subosito/flutter-action@v2` with `flutter-version-file: pubspec.yaml` requires a fixed version string and `enough_mail: ^3.0.0` requires Dart `>=3.11.5`. Android `minSdk` is `24` for `flutter_secure_storage: ^11.2.0`.
- **CI-002 (macOS Minute Conservation):** Restricted `ios-build` (`macos-latest`) to pushes on `main` and `workflow_dispatch`, while running `verify`, `privacy-guard`, and `secrets-scan` on every push and pull request.
- **CI-003 (Weekly Dependency Updates):** Added `.github/dependabot.yml` covering `pub` and `github-actions` on a weekly cadence.

### Step 2 — Local, Read-Only IMAP Module
- **S2-001 (`enough_mail` Read-Only Enforcement):** Used `enough_mail` `ImapClient.examineMailbox` (sending `EXAMINE`, never `SELECT`) and `BODY.PEEK` for both header batches (`200` UIDs/batch) and explicit `fetchMessageBody` fallbacks (256 KB cap), verifying `mailbox.isReadWrite == false`.
- **S2-002 (iCloud Username Fallback):** `ImapConfig.loginCandidates` tries the local username without the `@domain` first and falls back to the full email address if `AuthFailed` occurs, stripping all whitespace from app passwords while preserving dashes.
- **S2-003 (`n:*` Quirk & `UIDVALIDITY` Safety):** `ImapReaderService.fetchNewHeaders` discards `lastSyncedUid` on `UIDVALIDITY` change, filters out `uid <= lastSyncedUid` from `UID SEARCH UID <last+1>:*` responses, and advances `SyncState` only after all batches succeed without cancellation.
- **S2-004 (Hardware-Backed Credential Storage):** Added `SecureCredentialStore` (`flutter_secure_storage` v11 with RSA OAEP + AES-GCM on Android and `first_unlock_this_device` non-synchronizable iOS Keychain) and `FileLocalDataStore` persisting only `SyncState` and `SenderAggregate`, plus `wipeAll()`.

### Step 3 — One-Time Setup Wizard
- **S3-001 (Data-Driven Guides & Strict Schema Validation):** Bundled all Gmail, Yahoo, and iCloud setup copy, IMAP presets, troubleshooting tips, `lastVerified` dates, and revocation deep links in `assets/guides/provider_guides.json` (`GuideRepository` + `ProviderGuideCatalog`). Optional static HTTPS refresh sends zero cookies, user-agent, query parameters, or user identifiers (`ZeroIdentityHttpGuideFetcher`) and falls back silently to the bundled asset on network or schema errors (`GuideSchemaException`).
- **S3-002 (Guided Screens & Domain Auto-Detection):** Implemented `ProviderTilesScreen` (auto-matching `gmail.com`/`googlemail.com`, `yahoo.*`/`ymail.com`, and `icloud.com`/`me.com`/`mac.com` via `ProviderDomainMatcher`, disabled "More coming soon" tile, and "Why do I need this?" plain-language sheet), one-step-per-screen `GuideWizardScreen` (`Step N of M`, `info`/`openUrl`/`troubleshoot`/`input`, `Back`/`Done, next`), and `FinishCleanupTile` reusing the same per-provider revocation deep links.
- **S3-003 (Zero-Secret Progress Persistence & Clipboard Hygiene):** `FileWizardProgressStore` persists only `{guideId, stepIndex}` so users returning from an in-app browser tab or app kill resume on the exact step. Password paste strips whitespace while preserving dashes (`ImapConfig.normalizeAppPassword`), immediately offers a one-tap clipboard clear, writes credentials only to `CredentialStore` after a passing `testConnection()`, and maps typed IMAP exceptions to friendly localized copy (`ImapErrorMapper`).
- **S3-004 (Android Queries & Accessibility):** Added HTTPS `<queries>` (`VIEW` + `CustomTabsService`) in `AndroidManifest.xml` for Android 11+ `LaunchMode.inAppBrowserView`, with Material 3 light/dark themes, semantics labels, `>= 48dp` tap targets, and ARB localization (`lib/l10n/`).
- **S3-005 (Sign-In Error Guidance & Email Validation):** Added live email format validation (`ProviderDomainMatcher.isValidEmailFormat`) and non-blocking provider-domain mismatch hints (`ProviderDomainMatcher.matchesGuideDomains`) on both `ProviderTilesScreen` and `GuideWizardScreen`, a read-only `"Signing in as <email>"` line with an `Edit` action returning focus to the email field on the final wizard step when an email is already entered, and clearer `AuthFailed` copy prompting users to verify email spelling, new app password, and 2-Step Verification.

### Step 4 — Local Analysis Engine
- **S4-001 (Isolate Grouping by `List-Id` & Domain):** `InboxAnalysisEngine` offloads header grouping, cadence calculation, unsubscribe parsing, classification, and Noise Score calculation to `Isolate.run`. Messages sharing a valid RFC 2919 `List-Id` (`list:<id>`) group together even across rotated bounce addresses, while un-tagged mail groups by normalized `senderDomain` (`domain:<domain>`).
- **S4-002 (RFC 2047 & RFC 8058 Unsubscribe Precedence):** `decodeMimeEncodedHeader` decodes UTF-8/ISO-8859-1 Base64 and Quoted-Printable sender/subject headers including multi-byte byte sequences split across adjacent encoded-words. `parseListUnsubscribe` tolerates commas inside angle brackets, multiple `mailto:`/`https:` entries, and malformed/insecure tokens while preferring `oneClick` (RFC 8058 `List-Unsubscribe=One-Click` paired with valid `https:`) over `https`, `mailto`, and `none`.
- **S4-003 (Deterministic Rules, Noise Score & Local Overrides):** `RuleBasedHeaderAnalyzer` scores domain keywords, local-parts, normalized `List-Id`, in-memory subject regexes, and `Precedence: bulk`/`list` into `SenderCategory` with `[0.0, 1.0]` confidence and zero persisted subject/body strings. `SenderAnalysis` computes `emailsPerMonth` (30-day minimum denominator), inbox `noiseScore` (`0..100` / `InboxNoiseLevel`), `topNoisiestSenders` (capped at 10), and preserves user category overrides (`userCategoryOverride`) inside the existing `SenderAggregateStore` / `FileLocalDataStore` without adding another database.
- **S4-004 (Opt-In Isolated On-Device AI Adapter):** `OnDeviceAiAdapter` defaults to `DisabledOnDeviceAiAdapter` (`enableOnDeviceAi: false`) and receives only sanitized domain/`List-Id`/heuristic/count inputs with safe fallback and zero network or cloud AI API calls.
- **S4-005 (Debug-Only Local Scan Inspector — Replaced in Step 5):** Temporary `kDebugMode`-gated `DebugAnalysisScreen` verified Step 4 sync/aggregate rendering and was removed once Step 5's real Review scan flow went live.

### Step 5 — Free Scan Summary & Review Dashboard
- **S5-001 (Free Post-Scan Summary & Shell Flow):** `ReviewDashboardController` starts at `empty` (preserving existing shell navigation tests), shows static accessible `ReviewLoadingSkeleton` during local scans/store loads, opens `ScanSummaryScreen` (`"Free Scan Summary"`, subscriptions found, estimated monthly emails, Noise Score badge, lazy top-5 noisiest senders, `"Review and unsubscribe"` CTA) immediately after the first scan, and transitions into `ReviewScreen`'s dashboard. `AppShell` automatically resets review state when the Finish tab wipes local data.
- **S5-002 (Lazy Categorized Dashboard & Cached Filtering/Sorting):** `ReviewScreen` renders `CustomScrollView` summary cards (`Noise Score`, `Senders found`, `Emails / month`), scrollable category tabs (`All` + all `SenderCategory` tabs), search input, and 5 sort modes (`noisiest`, `mostMessages`, `highestFrequency`, `mostRecent`, `alphabetical`) over a keyed `SliverList.builder` (`findChildIndexCallback`). `ReviewDashboardController` caches filtered/sorted results so toggling Keep/Unsubscribe stays O(1) across 50k+ headers.
- **S5-003 (Prominent Entry Points & Per-Sender Category Override):** `Still receiving` (Step 6 placeholder) and `Delete my account` (Step 7 placeholder) appear prominently both at the top of the Review dashboard and on every sender card, alongside an `"Edit category"` bottom sheet updating `SenderAggregate.userCategoryOverride` inside the existing `FileLocalDataStore` / `InboxAnalysisEngine.withCategoryOverride` without persisting subjects or bodies.
- **S5-004 (Keep / Unsubscribe Selection State Only & Accessibility):** Per active category, `_KeepFavoritesPromptCard` encourages keeping 1–2 favourites and offers one-tap `"Bulk-select rest"` to select all remaining non-kept senders alongside a sticky bottom bar tracking live counts and disabled/stubbed proceed state (zero HTTP/mailto unsubscribe execution before Step 8). Interactive controls enforce `>= 48dp` targets, screen-reader `Semantics`/`liveRegion` announcements, and WCAG AA M3 tonal color pairs across light and dark themes.
- **S5-005 (Credential-Gated Real Scan, Progress/Cancel & Recovery States):** Replaced the temporary debug screen with `ReviewDashboardController` wired to `CredentialStore`, `ImapReaderService`, `SyncStateRepository`, `SenderAggregateStore`, and `InboxAnalysisEngine`. The `Scan` button is enabled only when credentials are stored; scanning renders a `LinearProgressIndicator` (live message counts when available) with a cooperative `Cancel` button (`CancellationToken`); and dedicated friendly states cover no results, offline/timeouts, and expired/rejected app passwords (with a `"Reconnect account"` action returning to Connect).

