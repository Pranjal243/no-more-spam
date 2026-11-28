// Plain test(): real file I/O in a temp directory is fine outside the
// widget-test zone. This is the only place the real stores touch disk.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

import '../helpers/memory_credentials.dart';

SenderAggregate _aggregate(String domain) => SenderAggregate(
      senderAddress: 'news@$domain',
      senderKey: 'domain:$domain',
      senderDomain: domain,
      messageCount: 4,
      lastReceivedAt: DateTime.utc(2026, 10, 20),
      hasListUnsubscribe: true,
      hasOneClickUnsubscribe: false,
      deletionGuideOpenedAt: DateTime.utc(2026, 11),
    );

Future<List<String>> _filesIn(Directory dir) async => <String>[
      await for (final entity in dir.list(recursive: true))
        if (entity is File) entity.uri.pathSegments.last,
    ]..sort();

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('offlist_step8_');
  });
  tearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  ({
    AppLocalDataStore store,
    FileWizardProgressStore progress,
    SecureCredentialStore credentials,
    MemorySecureStorageBackend keychain,
    OnboardingSessionController session,
  }) build({bool isProtected = true}) {
    final store = AppLocalDataStore(
      directoryProvider: () async => dir,
      protection: FixedFileProtection(isProtected: isProtected),
    );
    final progress = FileWizardProgressStore(
      directoryProvider: () async => dir,
      storageMode: store,
    );
    final keychain = MemorySecureStorageBackend();
    final credentials = SecureCredentialStore(backend: keychain);
    return (
      store: store,
      progress: progress,
      credentials: credentials,
      keychain: keychain,
      session: OnboardingSessionController(
        credentialStore: credentials,
        syncStateRepository: store,
        aggregateStore: store,
        progressStore: progress,
      ),
    );
  }

  test('wipeAll leaves no app files and no credentials behind', () async {
    final app = build();
    await ReinstallCredentialReset(
      credentialStore: app.credentials,
      directoryProvider: () async => dir,
    ).run();
    await app.credentials.write('gmail_imap', fakeCredentials);
    await app.store.saveAll(<SenderAggregate>[
      _aggregate('digest.example'),
      _aggregate('shop.example'),
    ]);
    await app.store.save(
      SyncState(
        providerId: 'gmail_imap',
        folder: 'INBOX',
        uidValidity: 7,
        lastSyncedUid: 120,
        lastSyncedAt: DateTime.utc(2026, 11, 20),
      ),
    );
    await app.progress.save(
      const WizardProgress(guideId: 'gmail_imap', stepIndex: 2),
    );

    expect(await _filesIn(dir), <String>[
      ReinstallCredentialReset.markerFileName,
      'inbox_reset_state.json',
      'inbox_reset_wizard_progress.json',
    ]);
    expect(app.keychain.values, isNotEmpty);

    await app.session.wipeAll();

    // Only the empty install marker stays: it holds no data and must survive
    // so the next launch does not mistake itself for a fresh install.
    expect(await _filesIn(dir), <String>[
      ReinstallCredentialReset.markerFileName,
    ]);
    expect(
      await File('${dir.path}/${ReinstallCredentialReset.markerFileName}')
          .length(),
      0,
    );
    expect(app.keychain.values, isEmpty);
    expect(await app.credentials.hasAny(), isFalse);
    expect(await app.store.loadAll(), isEmpty);
    expect(await app.store.lastSyncedAt(), isNull);
    expect(await app.progress.load(), isNull);
    expect(app.session.wipeCount, 1);
  });

  test('wipeAll runs every step even when one fails', () async {
    final app = build();
    await app.progress.save(
      const WizardProgress(guideId: 'gmail_imap', stepIndex: 1),
    );
    await app.store.saveAll(<SenderAggregate>[_aggregate('digest.example')]);
    final session = OnboardingSessionController(
      credentialStore: _ThrowingCredentialStore(),
      syncStateRepository: app.store,
      aggregateStore: app.store,
      progressStore: app.progress,
    );

    await expectLater(session.wipeAll(), throwsStateError);
    expect(await _filesIn(dir), isEmpty);
  });

  test('disconnect removes credentials only', () async {
    final app = build();
    await app.credentials.write('gmail_imap', fakeCredentials);
    await app.store.saveAll(<SenderAggregate>[_aggregate('digest.example')]);

    await app.session.disconnect();

    expect(await app.credentials.hasAny(), isFalse);
    expect(await app.store.loadAll(), hasLength(1));
    expect(app.session.wipeCount, 0);
  });

  test('memory-only mode writes neither sender data nor wizard progress',
      () async {
    final app = build(isProtected: false);
    await app.store.saveAll(<SenderAggregate>[_aggregate('digest.example')]);
    await app.progress.save(
      const WizardProgress(guideId: 'gmail_imap', stepIndex: 3),
    );

    expect(await _filesIn(dir), isEmpty);
    // Still available for this session.
    expect(await app.store.loadAll(), hasLength(1));
    expect(
      await app.progress.load(),
      const WizardProgress(guideId: 'gmail_imap', stepIndex: 3),
    );
  });

  group('ReinstallCredentialReset', () {
    test('clears credentials on the first run only', () async {
      final keychain = MemorySecureStorageBackend();
      final credentials = SecureCredentialStore(backend: keychain);
      final reset = ReinstallCredentialReset(
        credentialStore: credentials,
        directoryProvider: () async => dir,
      );
      // Left over in the Keychain from before an uninstall.
      await credentials.write('gmail_imap', fakeCredentials);

      expect(await reset.run(), isTrue);
      expect(await credentials.hasAny(), isFalse);

      await credentials.write('gmail_imap', fakeCredentials);
      expect(await reset.run(), isFalse);
      expect(await credentials.hasAny(), isTrue);
    });

    test('does nothing when the data directory is unavailable', () async {
      final keychain = MemorySecureStorageBackend();
      final credentials = SecureCredentialStore(backend: keychain);
      await credentials.write('gmail_imap', fakeCredentials);

      final cleared = await ReinstallCredentialReset(
        credentialStore: credentials,
        directoryProvider: () async => throw const FileSystemException('x'),
      ).run();

      expect(cleared, isFalse);
      expect(await credentials.hasAny(), isTrue);
    });
  });
}

final class _ThrowingCredentialStore implements CredentialStore {
  @override
  Future<void> clearAll() async => throw StateError('keychain unavailable');

  @override
  Future<void> delete(String providerId) async {}

  @override
  Future<bool> hasAny() async => true;

  @override
  Future<ProviderCredentials?> read(String providerId) async => null;

  @override
  Future<void> write(String providerId, ProviderCredentials c) async {}
}
