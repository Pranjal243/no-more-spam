import '../core/models/provider_credentials.dart';
import '../core/models/sync_state.dart';

/// Persistence contract for mailbox sync pointers.
///
/// Implementations may only persist [SyncState] and per-sender aggregates,
/// never message subjects, bodies, or raw credentials.
abstract interface class SyncStateRepository {
  /// Loads the saved [SyncState] for [providerId] and [folder], if any.
  Future<SyncState?> load(String providerId, String folder);

  /// Saves or updates [state].
  Future<void> save(SyncState state);

  /// Wipes all persisted sync checkpoints (used in Finish & Clean-up).
  Future<void> clearAll();

  /// Most recent `lastSyncedAt` across all saved checkpoints (the last
  /// completed scan), or `null` when none is saved.
  Future<DateTime?> lastSyncedAt();
}

/// Hardware-backed credential storage contract (Keychain / Keystore).
abstract interface class CredentialStore {
  /// Reads credentials for [providerId], or `null` if none are stored.
  Future<ProviderCredentials?> read(String providerId);

  /// Securely writes [credentials] for [providerId].
  Future<void> write(String providerId, ProviderCredentials credentials);

  /// Deletes stored credentials for [providerId].
  Future<void> delete(String providerId);

  /// Wipes all credentials during the Finish & Clean-up flow.
  Future<void> clearAll();

  /// Whether any credentials are stored.
  Future<bool> hasAny();
}
