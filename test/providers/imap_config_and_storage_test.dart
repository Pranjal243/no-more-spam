import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/core/core.dart';
import 'package:inbox_reset/data/data.dart';
import 'package:inbox_reset/providers/providers.dart';

final class _MemorySecureStorageBackend implements SecureStorageBackend {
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

void main() {
  group('ImapConfig', () {
    test('provides presets and strips whitespace while keeping dashes', () {
      final gmail = ImapConfig.gmail(
        email: 'user@gmail.com',
        appPassword: ' abcd efgh\tijkl\nmnop ',
      );
      expect(gmail.host, 'imap.gmail.com');
      expect(gmail.port, 993);
      expect(gmail.useSsl, isTrue);
      expect(gmail.appPassword, 'abcdefghijklmnop');

      final icloud = ImapConfig.icloud(
        email: 'alice@icloud.com',
        appPassword: ' abcd - efgh - ijkl - mnop ',
      );
      expect(icloud.host, 'imap.mail.me.com');
      expect(icloud.appPassword, 'abcd-efgh-ijkl-mnop');
      expect(
        icloud.loginCandidates,
        equals(<String>['alice', 'alice@icloud.com']),
      );

      final yahoo = ImapConfig.yahoo(
        email: 'user@yahoo.com',
        appPassword: 'pass word',
      );
      expect(yahoo.host, 'imap.mail.yahoo.com');
      expect(yahoo.loginCandidates, equals(<String>['user@yahoo.com']));
    });

    test('redacts email and app password in toString', () {
      final config = ImapConfig.gmail(
        email: 'secret@gmail.com',
        appPassword: 'super-secret-password',
      );
      final text = config.toString();
      expect(text, isNot(contains('secret@gmail.com')));
      expect(text, isNot(contains('super-secret-password')));
    });
  });

  group('EmailMessage', () {
    test('defaults plainTextBody to null and redacts PII in toString', () {
      final message = EmailMessage(
        uid: 12,
        from: 'digest@example.com',
        subject: 'Top Stories',
        date: DateTime.utc(2026, 11, 14),
        headers: const <String, String>{
          'list-unsubscribe': '<https://example.com/unsub>',
        },
      );

      expect(message.plainTextBody, isNull);
      final rendered = message.toString();
      expect(rendered, isNot(contains('digest@example.com')));
      expect(rendered, isNot(contains('Top Stories')));

      final header = message.toMessageHeader();
      expect(header.fromAddress, 'digest@example.com');
      expect(header.listUnsubscribe, '<https://example.com/unsub>');
    });
  });

  group('SecureCredentialStore and FileLocalDataStore', () {
    test('stores, reads, deletes, and wipes credentials safely', () async {
      final backend = _MemorySecureStorageBackend();
      final store = SecureCredentialStore(backend: backend);
      const creds = ProviderCredentials(
        email: 'user@gmail.com',
        secret: 'abcd-efgh',
        host: 'imap.gmail.com',
      );

      await store.write('gmail_imap', creds);
      expect(await store.read('gmail_imap'), equals(creds));

      await store.delete('gmail_imap');
      expect(await store.read('gmail_imap'), isNull);

      await store.write('gmail_imap', creds);
      await store.clearAll();
      expect(await store.read('gmail_imap'), isNull);
    });

    test('persists only SyncState and SenderAggregates, never subjects',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('inbox_reset_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final store = FileLocalDataStore(tempDir);
      final syncState = SyncState(
        providerId: 'gmail_imap',
        folder: 'INBOX',
        uidValidity: 42,
        lastSyncedUid: 150,
        lastSyncedAt: DateTime.utc(2026, 11, 14),
      );
      await store.save(syncState);
      expect(await store.load('gmail_imap', 'INBOX'), equals(syncState));

      final aggregates = <SenderAggregate>[
        SenderAggregate(
          senderAddress: 'news@example.com',
          displayName: 'Example News',
          messageCount: 12,
          lastReceivedAt: DateTime.utc(2026, 11, 14),
          hasListUnsubscribe: true,
          hasOneClickUnsubscribe: true,
        ),
      ];
      await store.saveAll(aggregates);
      expect(await store.loadAll(), equals(aggregates));

      await store.clearAll();
      expect(await store.load('gmail_imap', 'INBOX'), isNull);
      expect(await store.loadAll(), isEmpty);
    });
  });
}
