# Off My List: Privacy Policy

_Draft, last updated 28 November 2026. This is not legal advice. Every
statement below is based on what the app's code does in this repository, and
the in-app Privacy page (Settings → Privacy) says the same in shorter form._

Off My List cleans up your inbox on your phone. It has no server and no user
accounts, so nothing about you is collected, sold or shared with the
developer or anyone else.

**There are no user accounts, so there is no account to delete.** To remove
everything, use **Settings → Wipe all local data** or uninstall the app.

## What the app reads

- You connect your mailbox with an **app password** that you create at your
  email provider. Your main email password is never used.
- The app opens your inbox **read-only** (IMAP `EXAMINE` and `BODY.PEEK`). It
  never marks mail as read, moves, deletes or sends anything.
- From each message it reads only these **headers**: `From`, `Subject`,
  `Date`, `List-Unsubscribe`, `List-Unsubscribe-Post`, `List-Id` and
  `Precedence`, plus the message's IMAP ID and flags.
- The first scan covers the **last 30 days**. Later scans read only mail that
  arrived since the previous scan.
- When you unsubscribe from a sender, the app reads `From`, `Date`, `List-Id`,
  `List-Unsubscribe` and `List-Unsubscribe-Post` from that sender's newest
  message, to get a fresh unsubscribe link.
- It **never reads message bodies or attachments.**

## Used in memory only, never saved

- **Subject lines.** They are used only to sort senders into categories
  (for example "newsletter" or "shopping") while the app is open. They are
  never saved or shown.
- **Full unsubscribe links and addresses.** They often contain a code that
  identifies you, so they are read fresh when you unsubscribe and dropped
  right after. Only the method (one-click, web page or email) and the
  website's domain are kept.

## Saved on this device

| What | Where | Details |
|---|---|---|
| Your email address, app password, IMAP server and port | iOS Keychain or Android secure storage (encrypted with a key in the Android Keystore) | iOS: available after first unlock, **this device only** (not in backups, not moved to a new phone). |
| Sender list | One file in the app's private data folder | For each sender: address (addresses that look like they contain a tracking code are cut down to the domain; personal addresses at common email providers are kept as they are), display name, domain, mailing-list ID, number of emails, first and last date, emails per month, whether it offers unsubscribe, the unsubscribe method and its website domain (never the link), the category and how confident the app is, a category you chose, your unsubscribe status (with time, method, reason and the server's response code), and when you opened a deletion guide for it. |
| Scan checkpoint | Same file | Provider, folder, mailbox ID (`UIDVALIDITY`), last message ID read and time of the last scan, so the next scan reads only new mail. |
| Setup progress | A small file in the same folder | Which setup guide and which step you were on. Nothing else. |
| Install marker | An empty file in the same folder | Holds no data. It tells the app it has run before (see "Uninstalling" below). |

**How long:** until you wipe it, disconnect (removes the credentials only) or
uninstall the app. Nothing expires on its own and nothing is kept on a server.

The app never saves subjects, message bodies, full unsubscribe links or
anything you type other than your email address and app password.
It has no other preferences or settings files, and it keeps no copies of
downloaded guides on disk.

You can see what is stored right now in **Settings → What is stored on this
device**. That panel reads the real storage every time you open it: whether
credentials are saved, how many senders are stored, when you last scanned and
how scan results are protected.

## Backups and device protection

- **Android:** app backup is turned off (`allowBackup="false"`), and the
  data-extraction rules exclude every storage area from both cloud backup and
  device-to-device transfer. The app allows no unencrypted network traffic
  (`usesCleartextTraffic="false"`).
- **iOS:** the app's data folder is excluded from iCloud and computer backups
  and uses iOS file protection ("complete until first unlock"). The Keychain
  entry is marked "this device only".
- **Memory-only mode:** on iOS, scan results are written to disk only after
  the app confirms the data folder is excluded from backups, file protection
  is applied and the device has a passcode. If any of that can't be
  confirmed (for example, no passcode is set), the app saves no scan results
  or setup progress to disk and keeps them in memory for this session only.
  Settings shows which mode you're in.

## Where the app connects

The app connects only to:

1. **Your email provider's IMAP server**, over TLS (port 993 by default).
   The app refuses provider settings that turn TLS off. Your email address
   and app password go only there.
2. **Unsubscribe destinations you choose.** For each sender you choose to
   unsubscribe from, the app uses the sender's own unsubscribe option:
   - a **one-click request** (RFC 8058): an HTTPS `POST` to the sender's
     unsubscribe address, with no cookies, no app identifier (user agent) and
     up to three HTTPS-only redirects; or
   - the sender's **unsubscribe web page**, opened in the in-app browser; or
   - a **prefilled unsubscribe email**, opened in your own mail app for you to
     send.
3. **Pages you open by tapping a link**, in the in-app browser (Safari View
   Controller on iOS, Custom Tabs on Android): your email provider's help and
   app-password pages, a service's official account-deletion page, and GitHub
   to report an outdated guide or suggest a new one. The GitHub page is
   prefilled only with the guide's name or a website domain, never your
   address or any message data, and nothing is sent until you submit it
   yourself.

Like any website, the sites you open see your IP address and follow their
own privacy policies; the in-app browser handles their cookies under the
system's normal rules.

**Guides are built into the app and are not downloaded.** (The code can
refresh guides from a static HTTPS file with no personal data, cookies or
app identifier, but no download address is configured, so this never
happens.)

The app makes no other network connections.

## What the app never does

- No analytics, advertising, tracking or crash reporting, and no SDKs for
  them.
- No AI services. Senders are sorted on your phone with simple rules.
- No user accounts and no server. Nothing is sent to the developer.
- No reading of message bodies or attachments, and no changes to your
  mailbox.

## Copying text

If you tap **Copy** on the data-erasure request template, the template is
placed on your device's clipboard. It contains no personal details until you
add them.

## Payments

If you buy Pro, Google Play or the App Store handles the payment. The app
never sees your card details. (The current build contains no purchase code.)

## When you're done

1. Remove the app password at your email provider. The Finish tab links to
   the right page for your provider.
2. If you bought Pro, cancel the subscription in Google Play or the App
   Store.
3. Use **Wipe all local data**, or uninstall the app.

## Uninstalling

Uninstalling removes everything the app stored on this device. iOS normally
keeps Keychain entries after an app is deleted, so the first time the app
runs after an install it clears any credentials left over from an earlier
install.

## Children

The app is not directed at children and collects no data from anyone.

## Changes and contact

Changes to this policy are made in the public repository, where you can see
every change: <https://github.com/Pranjal243/no-more-spam>. For questions,
open an issue there.
