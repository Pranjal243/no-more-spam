import 'package:inbox_reset/inbox_reset.dart';

/// In-memory [SecureStorageBackend] standing in for Keychain / Keystore.
base class MemorySecureStorageBackend implements SecureStorageBackend {
  /// Stored entries.
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }

  @override
  Future<void> deleteAll() async => values.clear();

  @override
  Future<Map<String, String>> readAll() async => Map<String, String>.of(values);
}

/// [LocalFileProtection] with a fixed result.
final class FixedFileProtection implements LocalFileProtection {
  /// Creates a [FixedFileProtection]; [isProtected] picks the status.
  const FixedFileProtection({required this.isProtected});

  /// Whether the directory is reported protected.
  final bool isProtected;

  @override
  Future<LocalFileProtectionStatus> protect(_) async => isProtected
      ? LocalFileProtectionStatus.notApplicable
      : LocalFileProtectionStatus.failed;
}

/// Test credentials (fake address and password).
const ProviderCredentials fakeCredentials = ProviderCredentials(
  email: 'alex@example.com',
  secret: 'abcd-efgh-ijkl-mnop',
);
