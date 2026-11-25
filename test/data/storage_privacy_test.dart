import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

/// Token-bearing targets, shaped like real List-Unsubscribe values.
const _tokenUrl = 'https://links.news.example/unsub?u=8f3a9c2e7b1d4f6a9e0c3b5d'
    '&e=me%40gmail.com';
const _tokenMailto =
    'mailto:unsub-8f3a9c2e7b1d4f6a9e0c3b5d@lists.shop.example?subject=stop';

final class _RecordingProtection implements LocalFileProtection {
  final List<String> calls = <String>[];

  @override
  Future<void> protect(Directory directory) async {
    calls.add(directory.path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Unsubscribe targets are never persisted', () {
    test('a scan keeps only method and host, on disk and in memory', () async {
      final dir = await Directory.systemTemp.createTemp('offlist_targets_');
      addTearDown(() => dir.delete(recursive: true));
      final store = FileLocalDataStore(dir);

      final result =
          await const InboxAnalysisEngine(useIsolate: false).analyzeAndPersist(
        <MessageHeader>[
          MessageHeader(
            uid: 1,
            fromAddress: 'News <digest@news.example>',
            date: DateTime.utc(2026, 11),
            listId: '<weekly.news.example>',
            listUnsubscribe: '<$_tokenUrl>',
            listUnsubscribePost: 'List-Unsubscribe=One-Click',
          ),
          MessageHeader(
            uid: 2,
            fromAddress: 'Shop <deals@shop.example>',
            date: DateTime.utc(2026, 11, 2),
            listUnsubscribe: '<$_tokenMailto>',
          ),
        ],
        aggregateStore: store,
      );

      final raw =
          await File('${dir.path}/inbox_reset_state.json').readAsString();
      expect(raw, isNot(contains('8f3a9c2e7b1d4f6a9e0c3b5d')));
      expect(raw, isNot(contains('unsubscribeUrl')));
      expect(raw, isNot(contains('unsubscribeMailto')));
      expect(raw, isNot(contains('me%40gmail.com')));

      final saved = {
        for (final a in await store.loadAll()) a.senderDomain: a,
      };
      expect(
        saved['news.example']!.unsubscribeMethod,
        UnsubscribeMethod.oneClick,
      );
      expect(saved['news.example']!.unsubscribeHost, 'links.news.example');
      expect(
        saved['shop.example']!.unsubscribeMethod,
        UnsubscribeMethod.mailto,
      );
      expect(saved['shop.example']!.unsubscribeHost, 'lists.shop.example');

      for (final sender in result.senders) {
        expect(sender.unsubscribeInfo.httpsUrls, isEmpty);
        expect(sender.unsubscribeInfo.mailtoUris, isEmpty);
        expect(sender.unsubscribeInfo.targetHost, isNotNull);
      }
    });

    test('legacy files are scrubbed on first use; host is kept', () async {
      final dir = await Directory.systemTemp.createTemp('offlist_legacy_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/inbox_reset_state.json');
      await file.writeAsString(
        jsonEncode(<String, Object?>{
          'syncStates': <String, Object?>{},
          'senderAggregates': <Object?>[
            <String, Object?>{
              'senderAddress': 'digest@news.example',
              'senderKey': 'list:weekly.news.example',
              'messageCount': 3,
              'lastReceivedAt': '2026-11-01T00:00:00.000Z',
              'hasListUnsubscribe': true,
              'hasOneClickUnsubscribe': true,
              'unsubscribeMethod': 'oneClick',
              'unsubscribeUrl': _tokenUrl,
            },
            <String, Object?>{
              'senderAddress': 'deals@shop.example',
              'senderKey': 'domain:shop.example',
              'messageCount': 2,
              'lastReceivedAt': '2026-11-02T00:00:00.000Z',
              'hasListUnsubscribe': true,
              'hasOneClickUnsubscribe': false,
              'unsubscribeMethod': 'mailto',
              'unsubscribeMailto': _tokenMailto,
            },
          ],
        }),
      );

      final protection = _RecordingProtection();
      final store = AppLocalDataStore(
        directoryProvider: () async => dir,
        protection: protection,
      );
      final loaded = await store.loadAll();

      final raw = await file.readAsString();
      expect(raw, isNot(contains('8f3a9c2e7b1d4f6a9e0c3b5d')));
      expect(raw, isNot(contains('unsubscribeUrl')));
      expect(raw, isNot(contains('unsubscribeMailto')));
      expect(
        loaded.map((a) => a.unsubscribeHost),
        containsAll(<String>['links.news.example', 'lists.shop.example']),
      );
      expect(protection.calls, <String>[dir.path], reason: 'protected first');
    });

    test('a file without legacy targets is not rewritten', () async {
      final dir = await Directory.systemTemp.createTemp('offlist_clean_');
      addTearDown(() => dir.delete(recursive: true));
      final store = FileLocalDataStore(dir);
      await store.saveAll(<SenderAggregate>[
        SenderAggregate(
          senderAddress: 'a@b.example',
          messageCount: 1,
          lastReceivedAt: DateTime.utc(2026, 11),
          hasListUnsubscribe: false,
          hasOneClickUnsubscribe: false,
        ),
      ]);
      expect(await store.scrubLegacyUnsubscribeTargets(), isFalse);
    });
  });

  group('PlatformLocalFileProtection', () {
    const channel = PlatformLocalFileProtection.defaultChannel;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    void reply(Map<String, Object?> values, List<MethodCall> calls) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return values;
      });
    }

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('asks iOS to protect the directory and accepts a verified reply',
        () async {
      final calls = <MethodCall>[];
      reply(
        <String, Object?>{
          'excludedFromBackup': true,
          'protectionClass':
              PlatformLocalFileProtection.requiredProtectionClass,
          'isSimulator': false,
        },
        calls,
      );

      await const PlatformLocalFileProtection(isIOS: true)
          .protect(Directory('/data/app-support'));

      expect(calls.single.method, 'protectDirectory');
      expect(calls.single.arguments, <String, Object?>{
        'path': '/data/app-support',
      });
    });

    test('fails closed when backups are not excluded', () async {
      reply(
        <String, Object?>{
          'excludedFromBackup': false,
          'protectionClass':
              PlatformLocalFileProtection.requiredProtectionClass,
        },
        <MethodCall>[],
      );
      await expectLater(
        const PlatformLocalFileProtection(isIOS: true).protect(Directory('/x')),
        throwsStateError,
      );
    });

    test('fails closed on a device with a weaker protection class', () async {
      reply(
        <String, Object?>{
          'excludedFromBackup': true,
          'protectionClass': 'NSFileProtectionNone',
          'isSimulator': false,
        },
        <MethodCall>[],
      );
      await expectLater(
        const PlatformLocalFileProtection(isIOS: true).protect(Directory('/x')),
        throwsStateError,
      );
    });

    test('accepts the simulator, which has no data protection', () async {
      reply(
        <String, Object?>{
          'excludedFromBackup': true,
          'protectionClass': '',
          'isSimulator': true,
        },
        <MethodCall>[],
      );
      await const PlatformLocalFileProtection(isIOS: true)
          .protect(Directory('/x'));
    });

    test('is a no-op off iOS', () async {
      final calls = <MethodCall>[];
      reply(<String, Object?>{}, calls);
      await const PlatformLocalFileProtection(isIOS: false)
          .protect(Directory('/x'));
      expect(calls, isEmpty);
    });
  });

  group('Android backups', () {
    test('cloud backup and device transfer are both disabled', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );

      final rules =
          File('android/app/src/main/res/xml/data_extraction_rules.xml')
              .readAsStringSync();
      const domains = <String>[
        'root',
        'file',
        'database',
        'sharedpref',
        'external',
        'device_root',
        'device_file',
        'device_database',
        'device_sharedpref',
      ];
      for (final section in <String>['cloud-backup', 'device-transfer']) {
        final body = RegExp('<$section>(.*?)</$section>', dotAll: true)
            .firstMatch(rules)!
            .group(1)!;
        for (final domain in domains) {
          expect(
            body,
            contains('<exclude domain="$domain" path="." />'),
            reason: '$section must exclude $domain',
          );
        }
        expect(body, isNot(contains('<include')));
      }
    });
  });
}
