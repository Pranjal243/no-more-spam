import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/data/data.dart';
import 'package:inbox_reset/providers/providers.dart';

import '../helpers/fake_imap_server.dart';

final class _MemoryCredentialBackend implements SecureStorageBackend {
  final Map<String, String> _map = <String, String>{};

  @override
  Future<String?> read({required String key}) async => _map[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _map[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    _map.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _map.clear();
  }
}

void main() {
  late FakeImapServer server;

  setUp(() async {
    server = FakeImapServer();
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  ImapConfig localConfig({
    String email = 'user@example.com',
    String password = 'abcd-efgh-ijkl-mnop',
    String providerId = 'custom_imap',
  }) {
    return ImapConfig(
      host: InternetAddress.loopbackIPv4.address,
      port: server.port,
      useSsl: false,
      email: email,
      appPassword: password,
      providerId: providerId,
    );
  }

  group('ImapReaderService.testConnection', () {
    test('connects, logs in, runs EXAMINE INBOX, and logs out', () async {
      final protocolLog = <String>[];
      final service = ImapReaderService(
        config: localConfig(),
        protocolLogger: protocolLog.add,
      );

      await service.testConnection();

      expect(
        server.receivedCommands.any((c) => c.startsWith('EXAMINE ')),
        isTrue,
      );
      expect(
        server.receivedCommands.any((c) => c.startsWith('SELECT ')),
        isFalse,
      );
      expect(server.receivedCommands.last, 'LOGOUT');
      expect(
        protocolLog.any((line) => line.contains('EXAMINE INBOX')),
        isTrue,
      );
      expect(
        protocolLog.any((line) => line.contains('abcd-efgh-ijkl-mnop')),
        isFalse,
      );
    });

    test('tries local username then full address for iCloud', () async {
      server.acceptedUsernames = <String>{'alice@icloud.com'};
      final service = ImapReaderService(
        config: localConfig(
          email: 'alice@icloud.com',
          providerId: 'icloud_imap',
        ),
      );

      await service.testConnection();

      final cmds = server.receivedCommands;
      final loginCmds = cmds.where((c) => c.startsWith('LOGIN ')).toList();
      expect(loginCmds.length, 2);
      expect(loginCmds[0], contains('"alice"'));
      expect(loginCmds[1], contains('"alice@icloud.com"'));
    });

    test('throws AuthFailed on [AUTHENTICATIONFAILED]', () async {
      final service = ImapReaderService(
        config: localConfig(password: 'wrong-password'),
      );

      await expectLater(
        service.testConnection(),
        throwsA(
          isA<AuthFailed>().having(
            (e) => e.serverMessage,
            'serverMessage',
            contains('AUTHENTICATIONFAILED'),
          ),
        ),
      );
      expect(
        server.receivedCommands.any((c) => c.startsWith('EXAMINE ')),
        isFalse,
      );
    });

    test('throws ServerRejected preserving server message', () async {
      server.rejectCommandPrefix = 'EXAMINE';
      server.rejectCommandMessage = 'Mailbox temporarily unavailable';

      final service = ImapReaderService(config: localConfig());

      await expectLater(
        service.testConnection(),
        throwsA(
          isA<ServerRejected>().having(
            (e) => e.serverMessage,
            'serverMessage',
            contains('Mailbox temporarily unavailable'),
          ),
        ),
      );
    });

    test('throws TimeoutError when server stalls past timeout', () async {
      server.stallOnCommandPrefix = 'EXAMINE';
      final service = ImapReaderService(
        config: localConfig(),
        commandTimeout: const Duration(milliseconds: 120),
        maxRetries: 0,
      );

      await expectLater(
        service.testConnection(),
        throwsA(isA<TimeoutError>()),
      );
    });

    test('throws NetworkError when connection is refused', () async {
      await server.stop();
      final service = ImapReaderService(
        config: ImapConfig(
          host: InternetAddress.loopbackIPv4.address,
          port: 1,
          useSsl: false,
          email: 'user@example.com',
          appPassword: 'abcd',
        ),
        connectTimeout: const Duration(seconds: 2),
        maxRetries: 0,
      );

      await expectLater(
        service.testConnection(),
        throwsA(isA<NetworkError>()),
      );
    });
  });

  group('ImapReaderService.fetchNewHeaders', () {
    test('decodes RFC 2047 subjects and tolerates missing fields', () async {
      // Base64 for "Hello Café" in UTF-8: SGVsbG8gQ2Fmw6k=
      const cafeHeaders =
          'From: =?UTF-8?B?Q2Fmw6kgTmV3cw==?= <cafe@example.com>\r\n'
          'Subject: =?UTF-8?B?SGVsbG8gQ2Fmw6k=?=\r\n'
          ' Weekly\r\n'
          '\tUpdate\r\n'
          'Date: Sat, 14 Nov 2026 08:00:00 +0000\r\n'
          'List-Unsubscribe: <https://example.com/unsub>\r\n'
          'List-Unsubscribe-Post: List-Unsubscribe=One-Click\r\n'
          'List-Id: <cafe.example.com>\r\n'
          'Precedence: bulk\r\n\r\n';
      server.messages = const <FakeImapMessage>[
        FakeImapMessage(
          uid: 101,
          rawHeaders: cafeHeaders,
        ),
        FakeImapMessage(
          uid: 102,
          rawHeaders: 'From: bare@example.org\r\n\r\n',
        ),
      ];

      final service = ImapReaderService(
        config: localConfig(),
        now: () => DateTime.utc(2026, 11, 14, 12),
      );
      final initial = SyncState.initial(providerId: 'custom_imap');

      final result = await service.fetchNewHeaders(initial);

      expect(
        server.receivedCommands.any((c) => c == 'UID SEARCH SINCE 15-Oct-2026'),
        isTrue,
      );
      expect(result.messages.length, 2);

      final first = result.messages[0];
      expect(first.uid, 101);
      expect(first.from, 'cafe@example.com');
      expect(first.fromDisplayName, 'Café News');
      expect(first.subject, 'Hello Café Weekly Update');
      expect(first.plainTextBody, isNull);
      expect(first.headers['list-unsubscribe'], '<https://example.com/unsub>');
      expect(
        first.headers['list-unsubscribe-post'],
        'List-Unsubscribe=One-Click',
      );

      final second = result.messages[1];
      expect(second.uid, 102);
      expect(second.from, 'bare@example.org');
      expect(second.subject, '');
      expect(second.headers['list-unsubscribe'], isNull);

      expect(result.syncState.uidValidity, 1001);
      expect(result.syncState.lastSyncedUid, 102);
    });

    test('filters out UID <= lastSyncedUid for the IMAP n:* quirk', () async {
      server.messages = const <FakeImapMessage>[
        FakeImapMessage(
          uid: 100,
          rawHeaders: 'From: old@example.com\r\nSubject: Old\r\n\r\n',
        ),
      ];

      final service = ImapReaderService(config: localConfig());
      final state = SyncState(
        providerId: 'custom_imap',
        folder: 'INBOX',
        uidValidity: 1001,
        lastSyncedUid: 100,
        lastSyncedAt: DateTime.utc(2026, 11, 14),
      );

      final result = await service.fetchNewHeaders(state);

      expect(
        server.receivedCommands.any((c) => c == 'UID SEARCH UID 101:*'),
        isTrue,
      );
      expect(
        server.receivedCommands.any((c) => c.startsWith('UID FETCH ')),
        isFalse,
      );
      expect(result.messages, isEmpty);
      expect(result.syncState.lastSyncedUid, 100);
    });

    test('discards SyncState and resyncs when UIDVALIDITY changes', () async {
      server.uidValidity = 2002;
      server.messages = const <FakeImapMessage>[
        FakeImapMessage(
          uid: 1,
          rawHeaders: 'From: reset@example.com\r\nSubject: Rebuilt\r\n\r\n',
        ),
        FakeImapMessage(
          uid: 2,
          rawHeaders: 'From: second@example.com\r\nSubject: Two\r\n\r\n',
        ),
      ];

      final service = ImapReaderService(config: localConfig());
      final staleState = SyncState(
        providerId: 'custom_imap',
        folder: 'INBOX',
        uidValidity: 1001,
        lastSyncedUid: 500,
        lastSyncedAt: DateTime.utc(2026, 11),
      );

      final result = await service.fetchNewHeaders(staleState);

      expect(
        server.receivedCommands.any((c) => c.startsWith('UID SEARCH SINCE ')),
        isTrue,
      );
      expect(result.messages.length, 2);
      expect(result.syncState.uidValidity, 2002);
      expect(result.syncState.lastSyncedUid, 2);
    });

    test('batches UID FETCH requests and supports cancellation', () async {
      server.messages = List<FakeImapMessage>.generate(
        5,
        (index) => FakeImapMessage(
          uid: index + 1,
          rawHeaders: 'From: s$index@example.com\r\nSubject: M$index\r\n\r\n',
        ),
      );

      final service = ImapReaderService(
        config: localConfig(),
        batchSize: 2,
      );
      final token = CancellationToken();
      final progressEvents = <HeaderSyncProgress>[];

      await expectLater(
        service.fetchNewHeaders(
          SyncState.initial(providerId: 'custom_imap'),
          cancellationToken: token,
          onProgress: (progress) {
            progressEvents.add(progress);
            token.cancel();
          },
        ),
        throwsA(isA<ImapCancelledException>()),
      );

      expect(progressEvents.length, 1);
      expect(progressEvents.first.fetchedCount, 2);
      expect(progressEvents.first.totalEstimated, 5);
    });
  });

  group('ImapReaderService.fetchMessageBody and wipeAll', () {
    test('fetches plain text via BODY.PEEK with HTML fallback', () async {
      const rawHtmlBody =
          '<html><body><p>Click <a href="https://b.test/u">here</a>'
          '</p><script>bad()</script></body></html>';
      server.messages = const <FakeImapMessage>[
        FakeImapMessage(
          uid: 10,
          rawHeaders: 'From: a@example.com\r\n\r\n',
          rawBody: 'Plain unsubscribe text: https://example.com/u',
        ),
        FakeImapMessage(
          uid: 11,
          rawHeaders: 'From: b@example.com\r\n\r\n',
          bodyHeaders: 'Content-Type: text/html; charset=utf-8\r\n\r\n',
          rawBody: rawHtmlBody,
        ),
      ];

      final service = ImapReaderService(config: localConfig());

      final plain = await service.fetchMessageBody(10);
      expect(plain, contains('https://example.com/u'));

      final converted = await service.fetchMessageBody(11);
      expect(converted, 'Click here');
      expect(converted, isNot(contains('bad()')));
      expect(
        server.receivedCommands.any((c) => c.contains('STORE')),
        isFalse,
      );
    });

    test('wipeAll clears secure credentials and local data store', () async {
      final tempDir = await Directory.systemTemp.createTemp('inbox_wipe_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final credStore = SecureCredentialStore(
        backend: _MemoryCredentialBackend(),
      );
      final dataStore = FileLocalDataStore(tempDir);
      final service = ImapReaderService(
        config: localConfig(),
        credentialStore: credStore,
        syncStateRepository: dataStore,
        aggregateStore: dataStore,
      );

      await credStore.write(
        'custom_imap',
        const ProviderCredentials(
          email: 'user@example.com',
          secret: 'abcd-efgh-ijkl-mnop',
        ),
      );
      await dataStore.save(
        SyncState(
          providerId: 'custom_imap',
          folder: 'INBOX',
          uidValidity: 1001,
          lastSyncedUid: 5,
          lastSyncedAt: DateTime.utc(2026, 11, 14),
        ),
      );

      await service.wipeAll();

      expect(await credStore.read('custom_imap'), isNull);
      expect(await dataStore.load('custom_imap', 'INBOX'), isNull);
    });
  });
}
