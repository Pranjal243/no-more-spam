# Email Providers

`lib/providers` isolates all mailbox protocol logic behind `EmailProvider` and
`ProviderRegistry`. Analysis (`lib/analysis`) and UI (`lib/ui`) operate only on
`MessageHeader`, `EmailProvider`, and `ProviderCapabilities`.

## Adding a New Provider

1. **Implement `EmailProvider`:** Create a class in `lib/providers/` that
   implements `EmailProvider`:
   - `id`: Unique lowercase identifier (for example, `fastmail_jmap`).
   - `displayName`: User-facing label.
   - `capabilities`: Accurate `ProviderCapabilities` (default host/port, TLS,
     read-only `EXAMINE`, `UIDVALIDITY`, app-password guidance).
   - `connect(credentials)`: Authenticate strictly on-device without logging or
     transmitting credentials to any third-party backend.
   - `disconnect()`: Close sockets and clear in-memory session handles.
   - `listMessageHeaders(...)`: Open folders strictly read-only (`EXAMINE`,
     `BODY.PEEK`) and map results to `MessageHeader`.
2. **Register the Provider:** Register an instance in
   `ProviderRegistry.withDefaults()` (or via `registry.register(...)`).
3. **Add Onboarding Steps (Optional):** If the provider requires an app
   password, add a `ProviderSetupGuide` entry in `lib/onboarding/`.
4. **Verify:** Add unit tests with fixture headers in `test/providers/` and run
   `flutter analyze` and `flutter test`.

## Read-Only IMAP Module (`lib/providers/imap/`)

`ImapReaderService` uses `enough_mail` (`ImapClient`, `MimeMessage`, and
`MailCodec`) and `SecureCredentialStore` (`flutter_secure_storage`) for
100% on-device, read-only mailbox scanning:

- **Presets (`ImapConfig`):** `ImapConfig.gmail`, `ImapConfig.yahoo`, and
  `ImapConfig.icloud` (port 993, SSL/TLS). App passwords strip all whitespace
  while preserving dashes. iCloud automatically tries the local username first,
  then falls back to the full email address.
- **Strictly Read-Only:** Opens folders exclusively with `EXAMINE` (never
  `SELECT`) and fetches headers/text exclusively with `BODY.PEEK` (never
  setting `\Seen`). Write commands (`STORE`, `APPEND`, `EXPUNGE`, `DELETE`,
  `COPY`, `MOVE`, SMTP send) are never exposed.
- **Incremental Sync & Quirks:** Resets `lastSyncedUid` if `UIDVALIDITY`
  changes, searches `SINCE <30d>` on initial sync or `UID <last+1>:*` on
  incremental sync (filtering out `uid <= lastSyncedUid` to handle the IMAP
  `n:*` quirk), and fetches headers in batches of 200.
- **Typed Errors:** Maps failures to `AuthFailed`, `NetworkError`,
  `TimeoutError`, `TlsError`, `ServerRejected`, and `ImapCancelledException`.
- **Clean-Up:** Call `wipeAll()` to erase credentials from secure storage and
  local sync/aggregate files.
