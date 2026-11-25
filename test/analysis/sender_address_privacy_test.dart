import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

void main() {
  group('privacySafeSenderAddress', () {
    test('drops tokenised local parts at non-consumer domains', () {
      const tokenised = <String, String>{
        // '+' tag
        'notifications+ab12cd@shop.example': 'shop.example',
        // long run of digits
        'u-4839201@mailer.news.example': 'mailer.news.example',
        // long run of mixed hex
        'msg-8f3a9c2e7b1d@send.example': 'send.example',
        // bounce / return / reply followed by a token
        'bounces-1234-abcd@list.example': 'list.example',
        'bounce.x7Yq@esp.example': 'esp.example',
        'return_aBcD9@esp.example': 'esp.example',
        'reply-9fz@forum.example': 'forum.example',
        'Reply=Q3x@Forum.Example': 'forum.example',
      };
      tokenised.forEach((input, expected) {
        expect(privacySafeSenderAddress(input), expected, reason: input);
      });
    });

    test('keeps ordinary sender addresses', () {
      for (final address in <String>[
        'news@techdigest.example',
        'noreply@shop.example',
        'reply@forum.example',
        'returns@shop.example',
        'deadline@jobs.example',
        'team2024@events.example',
      ]) {
        expect(privacySafeSenderAddress(address), address, reason: address);
      }
    });

    test('never collapses consumer mail domains', () {
      for (final address in <String>[
        'jane.doe+newsletter@gmail.com',
        'bounce-1234567@yahoo.com',
        'reply-abc123@outlook.com',
        'a1b2c3d4e5f6a7b8@icloud.com',
        'someone+tag@yahoo.co.uk',
        'sam+x@hotmail.fr',
        'p+q@proton.me',
      ]) {
        expect(privacySafeSenderAddress(address), address, reason: address);
      }
    });

    test('scans store and show only the domain for tokenised senders',
        () async {
      final result = await const InboxAnalysisEngine(useIsolate: false)
          .analyze(<MessageHeader>[
        MessageHeader(
          uid: 1,
          fromAddress: 'Shop Updates <notifications+ab12cd@shop.example>',
          date: DateTime.utc(2026, 11),
        ),
        MessageHeader(
          uid: 2,
          fromAddress: 'Jane <jane.doe+news@gmail.com>',
          date: DateTime.utc(2026, 11, 2),
        ),
      ]);
      final byDomain = {
        for (final s in result.senders) s.senderDomain: s,
      };
      expect(byDomain['shop.example']!.primaryAddress, 'shop.example');
      expect(byDomain['shop.example']!.displayName, 'Shop Updates');
      expect(byDomain['gmail.com']!.primaryAddress, 'jane.doe+news@gmail.com');
      for (final aggregate in result.aggregates) {
        expect(jsonEncode(aggregate.toJson()), isNot(contains('ab12cd')));
      }
    });

    test('existing saved data is migrated on first use', () async {
      final dir = await Directory.systemTemp.createTemp('offlist_addr_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/inbox_reset_state.json');
      await file.writeAsString(
        jsonEncode(<String, Object?>{
          'senderAggregates': <Object?>[
            <String, Object?>{
              'senderAddress': 'bounces-88213977@list.example',
              'displayName': 'Weekly List',
              'messageCount': 2,
              'lastReceivedAt': '2026-11-01T00:00:00.000Z',
              'hasListUnsubscribe': false,
              'hasOneClickUnsubscribe': false,
            },
          ],
        }),
      );

      final store = FileLocalDataStore(dir);
      expect(await store.scrubLegacyUnsubscribeTargets(), isTrue);
      final raw = await file.readAsString();
      expect(raw, isNot(contains('88213977')));
      final saved = (await store.loadAll()).single;
      expect(saved.senderAddress, 'list.example');
      expect(saved.displayName, 'Weekly List');
    });
  });
}
