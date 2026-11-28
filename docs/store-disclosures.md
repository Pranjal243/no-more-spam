# Store privacy disclosures: proposed answers (draft)

_Draft, 28 November 2026. **These are drafts, not legal advice.** They are
based on the code in this repository as of Step 8 and on
[`privacy-policy.md`](privacy-policy.md). Re-check them before every
submission, and whenever the app gains a network call, SDK, purchase code or
new stored data. Anything marked **NEEDS HUMAN REVIEW** depends on how the
store reads its own definitions, and needs your call._

## Facts the answers rely on

- **No server and no SDKs.** Dependencies: `enough_mail` (IMAP),
  `flutter_secure_storage`, `path_provider`, `url_launcher`, `intl`,
  `material_ui`, and Flutter itself. There are no analytics, ads,
  crash-reporting, attribution or AI SDKs.
- **Nothing reaches the developer.** No code sends data to any address the
  developer controls.
- **On-device processing:**
  - Mail headers (From, Subject, Date, List-Unsubscribe,
    List-Unsubscribe-Post, List-Id, Precedence) are read from the user's own
    IMAP server and processed on the device.
  - Subjects are used in memory only.
  - Sender aggregates (no subjects or bodies) are stored on the device.
- **Network destinations:**
  - The user's IMAP server (TLS), with the user's email address and app
    password.
  - Senders' unsubscribe endpoints, chosen by the user per sender: HTTPS
    one-click `POST` with no cookies and no user agent, an unsubscribe web
    page in the in-app browser, or a `mailto:` the user sends from their own
    mail app.
  - Web pages the user taps: provider help pages, official account-deletion
    pages, and GitHub issue pages prefilled with a guide slug or a domain only.
- **No remote guide download is configured.**
- **No user accounts. No purchase code yet.**

## Apple App Store: App Privacy ("nutrition label")

Apple's test: data is "collected" when it is transmitted off the device in a
way that lets **you (the developer) or your third-party partners** access it
for longer than needed to handle the request in real time.

### Proposed overall answer: "Data Not Collected"

**Why:**
- Nothing is sent to the developer.
- There are no third-party partners (SDKs) in the app.
- Data sent to the user's own email provider goes to a service the user
  already has a relationship with, to do what the user asked: sign in and
  read their own mailbox. It is not sent to a partner of the developer.

**NEEDS HUMAN REVIEW:** confirm you agree that the user's own email provider
and senders' unsubscribe endpoints are not "third-party partners" in Apple's
sense. If you want the most conservative label instead, see the table.

| Apple category | What the app does | Proposed answer | Why / confidence |
|---|---|---|---|
| Contact Info: Email Address | Stored in the Keychain on the device. Sent only to the user's IMAP server to sign in. | Not collected | The developer never receives it. The IMAP server is the user's own provider, not a partner. **NEEDS HUMAN REVIEW** (conservative alternative: "Email Address, App Functionality, not linked, no tracking"). |
| Contact Info: Name, Phone, Address | Not used. | Not collected | Sure. |
| User Content: Emails or Text Messages | Reads headers (including subject lines) from the user's mailbox on the device. Subjects are kept in memory only. Sender address, display name and counts are stored on the device. Nothing goes to the developer. | Not collected | Processing happens only on the device. **NEEDS HUMAN REVIEW** (conservative alternative: "Emails or Text Messages, App Functionality, not linked, no tracking"). |
| User Content: other | The erasure-request template is copied to the clipboard only when the user taps Copy. | Not collected | Sure. |
| Identifiers: User ID, Device ID | None created or read. One-click requests send no user agent. | Not collected | Sure. Note that an unsubscribe link itself may contain the sender's own code for the user, which the user chooses to send back to that sender. **NEEDS HUMAN REVIEW** if you want to treat that as collection (it does not reach the developer). |
| Usage Data, Diagnostics | None. No analytics or crash reporting. | Not collected | Sure. |
| Purchases | No purchase code yet. StoreKit purchases handled entirely by Apple don't need to be declared unless the developer collects purchase history. | Not collected (today) | **NEEDS HUMAN REVIEW** when Pro is added: re-check if any receipt validation server or purchase SDK is used. |
| Location, Health, Financial, Contacts, Browsing/Search History, Sensitive Info, Other | None. | Not collected | Sure. |
| Tracking (ATT) | No tracking, no cross-app identifiers, no data brokers. | "No, we do not track" | Sure. No App Tracking Transparency prompt needed. |

### Other Apple items

- **Privacy Policy URL:** required. Host `docs/privacy-policy.md` at a public
  URL, for example on the guide site. **NEEDS HUMAN REVIEW** (no public URL
  exists yet).
- **Privacy manifest (`PrivacyInfo.xcprivacy`):**
  - The plugins ship their own manifests.
  - The app target may still need one declaring required-reason APIs it uses,
    for example file timestamp APIs used by `dart:io` file checks.
  - **NEEDS HUMAN REVIEW:** run Xcode's privacy report on an archive before
    submission.
- **Account deletion (Guideline 5.1.1(v)):** not applicable. There is no
  account creation.
- **Encryption export compliance:**
  - The app uses only standard TLS from the OS and Dart.
  - That usually qualifies for the exemption (`ITSAppUsesNonExemptEncryption`
    = `NO`).
  - **NEEDS HUMAN REVIEW.**

## Google Play: Data safety form

Google's test: "collection" means data is transmitted off the user's device.
Data that is accessed and processed only on the device is not collected.
"Sharing" means transferring data to a third party; transfers the user starts
themselves, where they would expect the data to be shared, are exempt.

### Proposed top-level answers

| Question | Proposed answer | Why / confidence |
|---|---|---|
| Does your app collect or share any of the required user data types? | **No** | Nothing goes to the developer or to any partner. Headers are processed on the device. **NEEDS HUMAN REVIEW:** Google says "collection" covers transmitting data off the device, and the app does send the user's email address and app password to the user's own IMAP server. See the conservative alternative below. |
| Is all of the user data collected by your app encrypted in transit? | Yes (if asked) | IMAP over TLS (guides with TLS off are rejected); unsubscribe requests are HTTPS only; Android cleartext traffic is disabled. Sure. |
| Do you provide a way for users to request that their data is deleted? | Yes (if asked) | Settings → Wipe all local data, plus uninstall. There is nothing on a server to delete. Sure. |
| Account deletion URL | Not applicable | The app has no account creation. Sure. |

### Conservative alternative (if you decide the IMAP sign-in counts as collection)

| Data type | Collected / shared | Purpose | Optional? | Processed ephemerally? |
|---|---|---|---|---|
| Personal info → Email address | Collected, not shared | App functionality | Required to use the app | No (stored on the device, sent to the IMAP server at each sign-in) |
| Messages → Emails | Collected, not shared | App functionality | Required | Yes for subjects (memory only); headers otherwise processed on the device |

Both answers would say "encrypted in transit: yes" and "users can request
deletion: yes (in-app wipe)". **NEEDS HUMAN REVIEW:** pick one answer and keep
it consistent with the privacy policy wording.

### Category-by-category (proposed "No" answers)

| Play category | What the app does | Answer | Confidence |
|---|---|---|---|
| Location | Not used. | Not collected | Sure |
| Personal info (name, email, IDs, address, phone, other) | Email address stored on the device and sent only to the user's IMAP server. | Not collected | **NEEDS HUMAN REVIEW** (see the conservative alternative) |
| Financial info | No purchase code yet. Google Play Billing, when added, is handled by Google. | Not collected | **NEEDS HUMAN REVIEW** when Pro is added |
| Health and fitness | Not used. | Not collected | Sure |
| Messages (emails, SMS, other) | Headers read and processed on the device. Subjects in memory only. Sender aggregates stored on the device. | Not collected | **NEEDS HUMAN REVIEW** (on-device processing is exempt, but confirm) |
| Photos, videos, audio, files and docs | Not used. | Not collected | Sure |
| Calendar, contacts | Not used. | Not collected | Sure |
| App activity (interactions, search history, installed apps) | Not collected or sent. Unsubscribe status and "guide opened" times stay on the device. | Not collected | Sure |
| Web browsing | The in-app browser is the system browser (Custom Tabs); the app doesn't see browsing. | Not collected | Sure |
| App info and performance (crash logs, diagnostics) | No crash reporting or diagnostics. | Not collected | Sure |
| Device or other IDs | None read or sent. One-click requests send no user agent. | Not collected | Sure |

### Other Google Play items

- **Privacy policy URL:** required, even when no data is collected. Same
  hosting need as for Apple. **NEEDS HUMAN REVIEW.**
- **Permissions:** `INTERNET` only (from Flutter), plus `<queries>` for
  opening HTTPS links and `mailto:`. No sensitive permissions.
- **Gmail and restricted scopes:** the app uses IMAP with an app password,
  not Google OAuth scopes, so Google's restricted-scope verification does not
  apply. **NEEDS HUMAN REVIEW:** confirm the listing doesn't suggest the app
  is a Google product.
- **Independent security review / "Data safety" badge:** optional. Not
  proposed.

## Keep these in sync

If any of these change, update the privacy policy, the in-app Privacy
strings (`privacy*` in `lib/l10n/app_en.arb`) and this file together:

- a new network call or a remote guide URL;
- any SDK;
- purchase code;
- any new stored field.
