import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

import '../helpers/fake_imap_server.dart';

final class _MemoryCredentialStore implements CredentialStore {
  @override
  Future<bool> hasAny() async => items.isNotEmpty;

  final Map<String, ProviderCredentials> items =
      <String, ProviderCredentials>{};

  @override
  Future<ProviderCredentials?> read(String providerId) async =>
      items[providerId];

  @override
  Future<void> write(String providerId, ProviderCredentials credentials) async {
    items[providerId] = credentials;
  }

  @override
  Future<void> delete(String providerId) async {
    items.remove(providerId);
  }

  @override
  Future<void> clearAll() async {
    items.clear();
  }
}

final class _MemoryCredentialBackend implements SecureStorageBackend {
  @override
  Future<Map<String, String>> readAll() async =>
      Map<String, String>.of(_values);

  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read({required String key}) async => _values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }
}

final class _StubRemoteFetcher implements GuideRemoteFetcher {
  _StubRemoteFetcher({this.payload, this.shouldThrow = false});

  final String? payload;
  final bool shouldThrow;
  Uri? lastRequestedUri;

  @override
  Future<String?> fetchJson(Uri uri) async {
    lastRequestedUri = uri;
    if (shouldThrow) {
      throw const SocketException('Offline');
    }
    return payload;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bundled provider_guides.json and GuideRepository', () {
    test('loads and validates bundled Gmail, Yahoo, and iCloud guides',
        () async {
      final repo = GuideRepository(assetBundle: rootBundle);
      final result = await repo.loadCatalog();

      expect(result.fromRemote, isFalse);
      expect(result.catalog.schemaVersion, 1);
      expect(result.catalog.providers.length, 3);

      final gmail = result.catalog.byId('gmail_imap')!;
      final yahoo = result.catalog.byId('yahoo_imap')!;
      final icloud = result.catalog.byId('icloud_imap')!;

      expect(gmail.imapPreset.host, 'imap.gmail.com');
      expect(yahoo.imapPreset.host, 'imap.mail.yahoo.com');
      expect(icloud.imapPreset.host, 'imap.mail.me.com');
      expect(gmail.steps.last.type, GuideStepType.input);
      expect(yahoo.steps.last.type, GuideStepType.input);
      expect(icloud.steps.last.type, GuideStepType.input);
      expect(gmail.cleanup, isNotNull);
      expect(yahoo.cleanup, isNotNull);
      expect(icloud.cleanup, isNotNull);
    });

    test('refreshes from valid static HTTPS URL and rejects malformed data',
        () async {
      final bundledRaw =
          await rootBundle.loadString(GuideRepository.bundledAssetPath);
      final decoded = jsonDecode(bundledRaw) as Map<String, dynamic>;
      final providers = List<dynamic>.from(
        decoded['providers'] as List<dynamic>,
      );
      final first = Map<String, dynamic>.from(
        providers.first as Map<String, dynamic>,
      );
      first['lastVerified'] = '2026-11-15';
      providers[0] = first;
      decoded['providers'] = providers;

      final validFetcher = _StubRemoteFetcher(payload: jsonEncode(decoded));
      final validRepo = GuideRepository(
        assetBundle: rootBundle,
        remoteFetcher: validFetcher,
        remoteUri: Uri.parse('https://guides.inboxreset.app/v1/guides.json'),
      );
      final refreshed = await validRepo.loadCatalog();
      expect(refreshed.fromRemote, isTrue);
      expect(refreshed.catalog.byId('gmail_imap')!.lastVerified, '2026-11-15');

      final malformedFetcher = _StubRemoteFetcher(
        payload: '{"schemaVersion": 1, "providers": [{"id": "bad"}]}',
      );
      final malformedRepo = GuideRepository(
        assetBundle: rootBundle,
        remoteFetcher: malformedFetcher,
        remoteUri: Uri.parse('https://guides.inboxreset.app/v1/guides.json'),
      );
      final fallbackFromBad = await malformedRepo.loadCatalog();
      expect(fallbackFromBad.fromRemote, isFalse);
      expect(fallbackFromBad.catalog.providers.length, 3);

      final throwingFetcher = _StubRemoteFetcher(shouldThrow: true);
      final offlineRepo = GuideRepository(
        assetBundle: rootBundle,
        remoteFetcher: throwingFetcher,
        remoteUri: Uri.parse('https://guides.inboxreset.app/v1/guides.json'),
      );
      final fallbackFromOffline = await offlineRepo.loadCatalog();
      expect(fallbackFromOffline.fromRemote, isFalse);

      final unsafeUriFetcher = _StubRemoteFetcher(payload: jsonEncode(decoded));
      final unsafeUriRepo = GuideRepository(
        assetBundle: rootBundle,
        remoteFetcher: unsafeUriFetcher,
        remoteUri: Uri.parse(
          'https://guides.inboxreset.app/guides.json?email=user@example.com',
        ),
      );
      final fallbackUnsafe = await unsafeUriRepo.loadCatalog();
      expect(fallbackUnsafe.fromRemote, isFalse);
      expect(unsafeUriFetcher.lastRequestedUri, isNull);
    });

    test('rejects http:// URLs in guide steps via schema validation', () async {
      const path = GuideRepository.bundledAssetPath;
      final raw = await rootBundle.loadString(path);
      final mutated = raw.replaceFirst('https://', 'http://');
      expect(
        () => ProviderGuideCatalog.fromJsonString(mutated),
        throwsA(isA<GuideSchemaException>()),
      );
    });
  });

  group('ProviderDomainMatcher', () {
    test('detects Gmail, Yahoo wildcard, and iCloud domains', () {
      expect(
        ProviderDomainMatcher.matchProviderId('user@gmail.com'),
        'gmail_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('USER@GOOGLEMAIL.COM'),
        'gmail_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('person@yahoo.com'),
        'yahoo_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('person@yahoo.co.uk'),
        'yahoo_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('person@ymail.com'),
        'yahoo_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('alice@icloud.com'),
        'icloud_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('alice@me.com'),
        'icloud_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('alice@mac.com'),
        'icloud_imap',
      );
      expect(
        ProviderDomainMatcher.matchProviderId('person@outlook.com'),
        isNull,
      );
      expect(ProviderDomainMatcher.matchProviderId('not-an-email'), isNull);
    });

    test('validates email format and matches against chosen provider guide',
        () async {
      expect(
        ProviderDomainMatcher.isValidEmailFormat('name@gmail.com'),
        isTrue,
      );
      expect(
        ProviderDomainMatcher.isValidEmailFormat('alice.smith+1@yahoo.co.uk'),
        isTrue,
      );
      expect(ProviderDomainMatcher.isValidEmailFormat(''), isFalse);
      expect(ProviderDomainMatcher.isValidEmailFormat('not-an-email'), isFalse);
      expect(ProviderDomainMatcher.isValidEmailFormat('name@gmail'), isFalse);
      expect(ProviderDomainMatcher.isValidEmailFormat('name@gmail.'), isFalse);
      expect(
        ProviderDomainMatcher.isValidEmailFormat('name @gmail.com'),
        isFalse,
      );

      final repository = GuideRepository(assetBundle: rootBundle);
      final catalog = await repository.loadBundled();
      final gmail = catalog.byId('gmail_imap')!;
      final yahoo = catalog.byId('yahoo_imap')!;
      final icloud = catalog.byId('icloud_imap')!;

      expect(
        ProviderDomainMatcher.matchesGuideDomains('name@gmail.com', gmail),
        isTrue,
      );
      expect(
        ProviderDomainMatcher.matchesGuideDomains('name@googlemail.com', gmail),
        isTrue,
      );
      expect(
        ProviderDomainMatcher.matchesGuideDomains('name@yahoo.com', gmail),
        isFalse,
      );
      expect(
        ProviderDomainMatcher.matchesGuideDomains('name@yahoo.co.jp', yahoo),
        isTrue,
      );
      expect(
        ProviderDomainMatcher.matchesGuideDomains('name@me.com', icloud),
        isTrue,
      );
      expect(ProviderDomainMatcher.indefiniteArticleFor('Gmail'), 'a');
      expect(ProviderDomainMatcher.indefiniteArticleFor('iCloud Mail'), 'an');
    });
  });

  group('FileWizardProgressStore', () {
    test('persists only guideId and stepIndex without sensitive fields',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('wizard_prog_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final store = FileWizardProgressStore(
        directoryProvider: () async => tempDir,
      );
      await store.save(
        const WizardProgress(guideId: 'icloud_imap', stepIndex: 2),
      );

      final loaded = await store.load();
      expect(
        loaded,
        const WizardProgress(guideId: 'icloud_imap', stepIndex: 2),
      );

      final file = File('${tempDir.path}/${store.fileName}');
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      expect(decoded.keys.toSet(), equals(<String>{'guideId', 'stepIndex'}));

      await store.clear();
      expect(await store.load(), isNull);
    });
  });

  group('ImapMailboxConnectionTester', () {
    test('normalizes password, falls back iCloud username, and saves cleanly',
        () async {
      final credStore = SecureCredentialStore(
        backend: _MemoryCredentialBackend(),
      );
      const guide = ProviderGuide(
        id: 'icloud_imap',
        displayName: 'iCloud Mail',
        imapPreset: GuideImapPreset(
          host: '127.0.0.1',
          port: 993,
          useSsl: false,
        ),
        steps: <GuideStep>[
          GuideStep(
            id: 'input',
            type: GuideStepType.input,
            title: 'Enter',
            body: 'Body',
            actionLabel: 'Test connection',
          ),
        ],
        troubleshooting: <GuideTroubleshootItem>[],
        lastVerified: '2026-11-01',
      );

      final server = FakeImapServer(
        acceptedUsernames: <String>{'alice@icloud.com'},
      );
      await server.start();
      addTearDown(server.stop);

      final liveGuide = ProviderGuide(
        id: guide.id,
        displayName: guide.displayName,
        imapPreset: GuideImapPreset(
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
          useSsl: false,
        ),
        steps: guide.steps,
        troubleshooting: guide.troubleshooting,
        lastVerified: guide.lastVerified,
      );

      final tester = ImapMailboxConnectionTester(credentialStore: credStore);
      await tester.testAndSave(
        guide: liveGuide,
        email: 'alice@icloud.com',
        appPassword: '  abcd - efgh - ijkl - mnop\n',
      );

      final saved = await credStore.read('icloud_imap');
      expect(saved, isNotNull);
      expect(saved!.email, 'alice@icloud.com');
      expect(saved.secret, 'abcd-efgh-ijkl-mnop');
    });

    test('does not save credentials when testConnection throws', () async {
      final credStore = _MemoryCredentialStore();
      final server = FakeImapServer(acceptedPassword: 'real-password');
      await server.start();
      addTearDown(server.stop);

      final guide = ProviderGuide(
        id: 'gmail_imap',
        displayName: 'Gmail',
        imapPreset: GuideImapPreset(
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
          useSsl: false,
        ),
        steps: const <GuideStep>[
          GuideStep(
            id: 'input',
            type: GuideStepType.input,
            title: 'Enter',
            body: 'Body',
            actionLabel: 'Test connection',
          ),
        ],
        troubleshooting: const <GuideTroubleshootItem>[],
        lastVerified: '2026-11-01',
      );

      final tester = ImapMailboxConnectionTester(credentialStore: credStore);
      await expectLater(
        tester.testAndSave(
          guide: guide,
          email: 'user@gmail.com',
          appPassword: 'wrong-password',
        ),
        throwsA(isA<AuthFailed>()),
      );
      expect(await credStore.read('gmail_imap'), isNull);
    });
  });
}
