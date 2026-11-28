import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/models/provider_credentials.dart';
import 'sync_state_repository.dart';

/// Abstraction over platform secure key-value storage for testability.
abstract interface class SecureStorageBackend {
  /// Reads the stored string for [key], or `null` if absent.
  Future<String?> read({required String key});

  /// Writes [value] under [key].
  Future<void> write({required String key, required String value});

  /// Deletes the entry at [key].
  Future<void> delete({required String key});

  /// Deletes all entries managed by this secure storage container.
  Future<void> deleteAll();

  /// Reads every entry in this secure storage container.
  Future<Map<String, String>> readAll();
}

/// Default [SecureStorageBackend] backed by OS Keychain (iOS) and Keystore
/// (Android) via `flutter_secure_storage`.
final class FlutterSecureStorageBackend implements SecureStorageBackend {
  /// Creates a [FlutterSecureStorageBackend].
  FlutterSecureStorageBackend({FlutterSecureStorage? storage})
      : _storage = storage ?? _defaultStorage();

  final FlutterSecureStorage _storage;

  static FlutterSecureStorage _defaultStorage() {
    return const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    );
  }

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();

  @override
  Future<Map<String, String>> readAll() => _storage.readAll();
}

/// Hardware-backed [CredentialStore] implementation.
///
/// Never logs secrets or email addresses and uses namespaced keys.
final class SecureCredentialStore implements CredentialStore {
  /// Creates a [SecureCredentialStore] backed by [backend].
  SecureCredentialStore({SecureStorageBackend? backend})
      : _backend = backend ?? FlutterSecureStorageBackend();

  static const String _keyPrefix = 'inbox_reset.credentials.';

  final SecureStorageBackend _backend;

  String _storageKey(String providerId) => '$_keyPrefix$providerId';

  @override
  Future<ProviderCredentials?> read(String providerId) async {
    final raw = await _backend.read(key: _storageKey(providerId));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    final email = decoded['email'];
    final secret = decoded['secret'];
    final host = decoded['host'];
    final port = decoded['port'];
    if (email is! String || secret is! String) {
      return null;
    }
    return ProviderCredentials(
      email: email,
      secret: secret,
      host: host is String ? host : null,
      port: port is int ? port : 993,
    );
  }

  @override
  Future<void> write(
    String providerId,
    ProviderCredentials credentials,
  ) async {
    final payload = jsonEncode(<String, Object?>{
      'email': credentials.email,
      'secret': credentials.secret,
      if (credentials.host != null) 'host': credentials.host,
      'port': credentials.port,
    });
    await _backend.write(key: _storageKey(providerId), value: payload);
  }

  @override
  Future<void> delete(String providerId) =>
      _backend.delete(key: _storageKey(providerId));

  @override
  Future<void> clearAll() => _backend.deleteAll();

  @override
  Future<bool> hasAny() async {
    final all = await _backend.readAll();
    return all.keys.any((key) => key.startsWith(_keyPrefix));
  }
}
