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
