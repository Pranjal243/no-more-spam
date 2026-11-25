import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

final class _SpyOnDeviceAiAdapter implements OnDeviceAiAdapter {
  _SpyOnDeviceAiAdapter({
    this.shouldThrow = false,
  });

  final bool shouldThrow;
  int callCount = 0;

  @override
  bool get isSupported => true;

  @override
  bool get isEnabled => true;

  @override
  Future<SenderClassification?> refineClassification(
    OnDeviceAiClassificationInput input,
  ) async {
    callCount++;
    if (shouldThrow) {
      throw StateError('Simulated local runtime failure');
    }
    if (input.senderDomain == 'unknown-digest.example') {
      return const SenderClassification(
        category: SenderCategory.newsletters,
        confidence: 0.91,
        matchedSignals: <String>['local_llm:digest'],
      );
    }
    return null;
  }
}

void main() {
  group('Header parsing helpers', () {
    test('decodes RFC 2047 UTF-8 Base64, QP, ISO-8859-1, and split bytes', () {
      final encodedPayload = base64.encode(utf8.encode('Café News'));
      final utf8Base64 = '=?UTF-8?B?$encodedPayload?=';
      expect(decodeMimeEncodedHeader(utf8Base64), 'Café News');

      expect(
        decodeMimeEncodedHeader('=?UTF-8?Q?T=C3=A4glicher_Digest?='),
        'Täglicher Digest',
      );

      expect(
        decodeMimeEncodedHeader('=?ISO-8859-1?Q?Se=F1or_Deals?='),
        'Señor Deals',
      );

      // Multi-byte UTF-8 codepoint split across two adjacent encoded words.
      expect(
        decodeMimeEncodedHeader('=?UTF-8?Q?Caf=C3?= =?UTF-8?Q?=A9_Team?='),
        'Café Team',
      );

      // Quoted bracketed From format and malformed token safety.
      final embedded = parseSenderIdentity(
        '"Weekly, Digest" <digest@READ.Example.>',
        null,
      );
      expect(embedded.address, 'digest@read.example.');
      expect(embedded.domain, 'read.example');
      expect(embedded.displayName, 'Weekly, Digest');

      expect(
        decodeMimeEncodedHeader('=?UTF-8?B?%%%invalid%%%?='),
        '=?UTF-8?B?%%%invalid%%%?=',
      );

      final embeddedEncoded = parseSenderIdentity(
        '=?ISO-8859-1?Q?Caf=E9_Weekly?= <news@cafe-weekly.example>',
        null,
      );
      expect(embeddedEncoded.displayName, 'Café Weekly');
      expect(embeddedEncoded.address, 'news@cafe-weekly.example');
      expect(embeddedEncoded.domain, 'cafe-weekly.example');

      expect(normalizeListId('<unclosed.list.example'), isNull);
      expect(normalizeListId('singlelabel'), isNull);
    });

    test('parses missing, multiple, malformed, and one-click List-Unsubscribe',
        () {
      expect(parseListUnsubscribe(null, null), ParsedUnsubscribe.none);
      expect(parseListUnsubscribe('   ', null), ParsedUnsubscribe.none);

      // Multiple mailto + https entries mixed with insecure/malformed entries.
      final mixed = parseListUnsubscribe(
        '<mailto:first@example.com?subject=stop>, '
        '<http://insecure.example.com/unsub>, '
        '<javascript:alert(1)>, '
        '<https://app.example.com/u?id=1,2>, '
        '<mailto:second@example.com>, '
        '<https://app.example.com/u2>, '
        '<unclosed-uri',
        null,
      );
      expect(mixed.bestMethod, UnsubscribeMethod.https);
      expect(
        mixed.httpsUrls.map((uri) => uri.toString()).toList(),
        equals(<String>[
          'https://app.example.com/u?id=1,2',
          'https://app.example.com/u2',
        ]),
      );
      expect(
        mixed.mailtoUris.map((uri) => uri.toString()).toList(),
        equals(<String>[
          'mailto:first@example.com?subject=stop',
          'mailto:second@example.com',
        ]),
      );

      // One-Click requires a valid https:// target per RFC 8058.
      final oneClick = parseListUnsubscribe(
        '<mailto:unsub@deals.example>, <https://deals.example/one-click>',
        'List-Unsubscribe=One-Click',
      );
      expect(oneClick.bestMethod, UnsubscribeMethod.oneClick);
      expect(oneClick.isOneClick, isTrue);

      final mailtoWithOneClickPost = parseListUnsubscribe(
        '<mailto:unsub@legacy.example>, <https:///missing-host>',
        'List-Unsubscribe=One-Click',
      );
      expect(mailtoWithOneClickPost.bestMethod, UnsubscribeMethod.mailto);
      expect(mailtoWithOneClickPost.isOneClick, isFalse);

      final malformedOnly = parseListUnsubscribe(
        '<mailto:not-an-email>, <http://plain.example/x>, <>',
        'List-Unsubscribe=One-Click',
      );
      expect(malformedOnly.bestMethod, UnsubscribeMethod.none);
    });
  });

  group('RuleBasedHeaderAnalyzer', () {
    const analyzer = RuleBasedHeaderAnalyzer();

    test('categorizes domains, List-Ids, subjects, and Precedence: bulk', () {
      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 1,
            fromAddress: 'digest@substack.com',
            subject: 'Issue #42 Morning Briefing',
            date: DateTime.utc(2026, 10),
            listId: 'Tech Roundup <tech.substack.com>',
            listUnsubscribe: '<https://substack.com/unsub>',
          ),
        ]),
        SenderCategory.newsletters,
      );

      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 2,
            fromAddress: 'alerts@linkedin.com',
            subject: 'You have a new connection request',
            date: DateTime.utc(2026, 10, 2),
          ),
        ]),
        SenderCategory.social,
      );

      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 3,
            fromAddress: 'alerts@indeed.com',
            subject: 'New jobs matching Mobile Engineer',
            date: DateTime.utc(2026, 10, 3),
          ),
        ]),
        SenderCategory.jobAlerts,
      );

      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 4,
            fromAddress: 'billing@stripe.com',
            subject: 'Your receipt and invoice #1042',
            date: DateTime.utc(2026, 10, 4),
          ),
        ]),
        SenderCategory.finance,
      );

      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 5,
            fromAddress: 'confirmations@united.com',
            subject: 'Flight confirmation and boarding pass',
            date: DateTime.utc(2026, 10, 5),
          ),
        ]),
        SenderCategory.travel,
      );

      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 6,
            fromAddress: 'releases@linear.app',
            subject: 'Release notes: Changelog v2.8',
            date: DateTime.utc(2026, 10, 6),
          ),
        ]),
        SenderCategory.productUpdates,
      );

      expect(
        analyzer.classifySender(<MessageHeader>[
          MessageHeader(
            uid: 7,
            fromAddress: 'dart-users@googlegroups.com',
            subject: '[dart-users] Discussion digest for October',
            date: DateTime.utc(2026, 10, 7),
            precedence: 'list',
          ),
        ]),
        SenderCategory.forums,
      );

      final bulkResult = analyzer.classifyWithConfidence(<MessageHeader>[
        MessageHeader(
          uid: 8,
          fromAddress: 'mailer@mystery-brand.example',
          subject: 'Weekend announcement',
          date: DateTime.utc(2026, 10, 8),
          precedence: 'bulk',
          listUnsubscribe: '<https://mystery-brand.example/u>',
        ),
      ]);
      expect(bulkResult.category, SenderCategory.promotions);
      expect(bulkResult.confidence, greaterThan(0.35));
      expect(bulkResult.matchedSignals, contains('precedence:bulk'));
      expect(bulkResult.matchedSignals.join(','), isNot(contains('Weekend')));

      final personalResult = analyzer.classifyWithConfidence(<MessageHeader>[
        MessageHeader(
          uid: 9,
          fromAddress: 'alex@friend-domain.example',
          subject: 'Lunch on Tuesday?',
          date: DateTime.utc(2026, 10, 9),
        ),
      ]);
      expect(personalResult.category, SenderCategory.other);
      expect(personalResult.confidence, 0.25);
    });
  });

  group('InboxAnalysisEngine', () {
    const engine = InboxAnalysisEngine();

    test('returns clean calm result for an empty inbox in isolate', () async {
      final result = await engine.analyze(const <MessageHeader>[]);
      expect(result.ranInIsolate, isTrue);
      expect(result.totalMessages, 0);
      expect(result.senders, isEmpty);
      expect(result.topNoisiestSenders, isEmpty);
      expect(result.noiseScore, 0);
      expect(result.noiseLevel, InboxNoiseLevel.calm);
    });

    test('groups by List-Id and domain inside isolate and computes rates',
        () async {
      final headers = <MessageHeader>[
        // Rotated bounce addresses sharing one List-Id over 90 days (6 msgs).
        for (var i = 0; i < 6; i++)
          MessageHeader(
            uid: 100 + i,
            fromAddress: 'bounce-$i@esp-mailer.example',
            fromDisplayName: i == 5
                ? '=?UTF-8?Q?Tech_Briefing_Caf=C3=A9?='
                : 'Tech Briefing',
            subject: 'Weekly digest #$i',
            date: DateTime.utc(2026, 7).add(Duration(days: i * 18)),
            listId: 'Weekly Digest <digest.techbrief.example>',
            listUnsubscribe: i == 5
                ? '<mailto:u@techbrief.example>, <https://techbrief.example/1c>'
                : '<mailto:u@techbrief.example>',
            listUnsubscribePost: i == 5 ? 'List-Unsubscribe=One-Click' : null,
            precedence: 'bulk',
          ),
        // Same ESP domain, different List-Id stays cleanly separated.
        MessageHeader(
          uid: 200,
          fromAddress: 'bounce-99@esp-mailer.example',
          fromDisplayName: 'Flash Deals',
          subject: '50% off flash sale today only',
          date: DateTime.utc(2026, 9, 29),
          listId: '<deals.shopco.example>',
          listUnsubscribe: '<https://shopco.example/unsub>',
        ),
        // Two addresses from one domain without List-Id merge by domain.
        MessageHeader(
          uid: 300,
          fromAddress: 'offers@acme-store.example',
          subject: 'Coupon for free shipping',
          date: DateTime.utc(2026, 9, 10),
          listUnsubscribe: '<mailto:stop@acme-store.example>',
        ),
        MessageHeader(
          uid: 301,
          fromAddress: 'promo@acme-store.example',
          subject: 'Clearance sale save \$20',
          date: DateTime.utc(2026, 9, 25),
        ),
      ];

      final result = await engine.analyze(
        headers,
        referenceNow: DateTime.utc(2026, 10),
      );

      expect(result.ranInIsolate, isTrue);
      expect(result.totalMessages, 9);
      expect(result.uniqueSenders, 3);
      expect(result.noiseScore, inInclusiveRange(1, 100));

      final digest = result.senders.firstWhere(
        (sender) => sender.senderKey == 'list:digest.techbrief.example',
      );
      expect(digest.messageCount, 6);
      expect(digest.displayName, 'Tech Briefing Café');
      expect(digest.firstSeen, DateTime.utc(2026, 7));
      expect(digest.lastSeen, DateTime.utc(2026, 9, 29));
      expect(digest.emailsPerMonth, 2.0);
      expect(digest.unsubscribeMethod, UnsubscribeMethod.oneClick);
      expect(digest.detectedCategory, SenderCategory.newsletters);

      final shopDeals = result.senders.firstWhere(
        (sender) => sender.senderKey == 'list:deals.shopco.example',
      );
      expect(shopDeals.unsubscribeMethod, UnsubscribeMethod.https);
      expect(shopDeals.detectedCategory, SenderCategory.promotions);

      final acme = result.senders.firstWhere(
        (sender) => sender.senderKey == 'domain:acme-store.example',
      );
      expect(acme.messageCount, 2);
      expect(acme.emailsPerMonth, 2.0);
      expect(acme.unsubscribeMethod, UnsubscribeMethod.mailto);
      expect(acme.detectedCategory, SenderCategory.promotions);
    });

    test('computes Noise Score and caps topNoisiestSenders at 10', () async {
      final headers = <MessageHeader>[];
      var nextUid = 1;

      for (var senderIdx = 1; senderIdx <= 14; senderIdx++) {
        // Higher index sends more emails so ranking order is clear.
        final count = senderIdx * 2;
        for (var j = 0; j < count; j++) {
          headers.add(
            MessageHeader(
              uid: nextUid++,
              fromAddress: 'deals@promo$senderIdx.example',
              subject: '40% off flash sale limited time',
              date: DateTime.utc(2026, 9).add(Duration(hours: j * 12)),
              precedence: 'bulk',
              listUnsubscribe: '<https://promo$senderIdx.example/unsub>',
              listUnsubscribePost: 'List-Unsubscribe=One-Click',
            ),
          );
        }
      }

      final result = await engine.analyze(headers);
      expect(result.uniqueSenders, 14);
      expect(result.topNoisiestSenders.length, 10);
      expect(result.noiseScore, greaterThanOrEqualTo(75));
      expect(result.noiseLevel, InboxNoiseLevel.overwhelming);

      expect(
        result.topNoisiestSenders.first.senderDomain,
        'promo14.example',
      );
      expect(
        result.topNoisiestSenders.last.senderDomain,
        'promo5.example',
      );
    });

    test('persists aggregates without subjects/bodies and preserves overrides',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('inbox_step4_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      const acmeUnsub =
          '<mailto:stop@acme-retail.example>, <https://acme-retail.example/u>';
      final store = FileLocalDataStore(tempDir);
      final headers = <MessageHeader>[
        MessageHeader(
          uid: 1,
          fromAddress: 'deals@acme-retail.example',
          fromDisplayName: '=?UTF-8?B?QWNtZSBEZWFscw==?=',
          subject: 'SECRET_SUBJECT_MUST_NOT_BE_WRITTEN_TO_DISK',
          date: DateTime.utc(2026, 10),
          listUnsubscribe: acmeUnsub,
          listUnsubscribePost: 'List-Unsubscribe=One-Click',
          precedence: 'bulk',
        ),
        MessageHeader(
          uid: 2,
          fromAddress: 'receipts@bank.example',
          subject: 'ANOTHER_SENSITIVE_SUBJECT_NEVER_SAVED',
          date: DateTime.utc(2026, 10, 2),
        ),
      ];

      final initial = await engine.analyzeAndPersist(
        headers,
        aggregateStore: store,
      );
      expect(initial.aggregates.length, 2);

      // Verify raw persisted JSON file contains zero subjects or bodies.
      final jsonFile = File('${tempDir.path}/inbox_reset_state.json');
      final rawJson = await jsonFile.readAsString();
      expect(
        rawJson,
        isNot(contains('SECRET_SUBJECT_MUST_NOT_BE_WRITTEN_TO_DISK')),
      );
      expect(
        rawJson,
        isNot(contains('ANOTHER_SENSITIVE_SUBJECT_NEVER_SAVED')),
      );
      expect(rawJson, contains('oneClick'));

      // Apply local user category override and verify persistence.
      final overridden = await engine.updateCategoryOverride(
        aggregateStore: store,
        senderKeyOrAddress: 'domain:acme-retail.example',
        category: SenderCategory.newsletters,
      );
      expect(overridden, isNotNull);
      expect(overridden!.category, SenderCategory.promotions);
      expect(overridden.userCategoryOverride, SenderCategory.newsletters);
      expect(overridden.effectiveCategory, SenderCategory.newsletters);

      // Re-analyzing preserves saved local user override.
      final reAnalyzed = await engine.analyzeAndPersist(
        headers,
        aggregateStore: store,
      );
      final acmeAfter = reAnalyzed.senders.firstWhere(
        (sender) => sender.senderKey == 'domain:acme-retail.example',
      );
      expect(acmeAfter.detectedCategory, SenderCategory.promotions);
      expect(acmeAfter.userCategoryOverride, SenderCategory.newsletters);
      expect(acmeAfter.effectiveCategory, SenderCategory.newsletters);

      final loadedAggregates = await store.loadAll();
      final persistedAcme = loadedAggregates.firstWhere(
        (agg) => agg.senderKey == 'domain:acme-retail.example',
      );
      expect(persistedAcme.effectiveCategory, SenderCategory.newsletters);

      // Clearing the override reverts effectiveCategory to detectedCategory.
      final cleared = await engine.updateCategoryOverride(
        aggregateStore: store,
        senderKeyOrAddress: 'domain:acme-retail.example',
      );
      expect(cleared!.userCategoryOverride, isNull);
      expect(cleared.effectiveCategory, SenderCategory.promotions);
    });

    test('keeps optional on-device AI adapter strictly off by default',
        () async {
      final spy = _SpyOnDeviceAiAdapter();
      final defaultEngine = InboxAnalysisEngine(onDeviceAiAdapter: spy);

      final headers = <MessageHeader>[
        MessageHeader(
          uid: 1,
          fromAddress: 'hello@unknown-digest.example',
          date: DateTime.utc(2026, 10, 5),
        ),
      ];

      final baseline = await defaultEngine.analyze(headers);
      expect(spy.callCount, 0);
      expect(baseline.senders.single.effectiveCategory, SenderCategory.other);

      final optedInEngine = InboxAnalysisEngine(
        onDeviceAiAdapter: spy,
        enableOnDeviceAi: true,
      );
      final refined = await optedInEngine.analyze(headers);
      expect(spy.callCount, 1);
      expect(
        refined.senders.single.effectiveCategory,
        SenderCategory.newsletters,
      );
      expect(
        refined.senders.single.matchedSignals,
        contains('adapter:on_device_ai'),
      );

      final failingEngine = InboxAnalysisEngine(
        onDeviceAiAdapter: _SpyOnDeviceAiAdapter(shouldThrow: true),
        enableOnDeviceAi: true,
      );
      final safeFallback = await failingEngine.analyze(headers);
      expect(
        safeFallback.senders.single.effectiveCategory,
        SenderCategory.other,
      );
    });
  });

  group('InboxAnalysisEngine.mergeAggregates', () {
    SenderAggregate agg({
      required int count,
      required DateTime first,
      required DateTime last,
      UnsubscribeMethod method = UnsubscribeMethod.none,
      String? url,
      SenderCategory category = SenderCategory.newsletters,
      double confidence = 0.5,
      SenderCategory? override,
      String key = 'list:weekly.news.example',
    }) =>
        SenderAggregate(
          senderAddress: 'digest@news.example',
          senderKey: key,
          messageCount: count,
          firstReceivedAt: first,
          lastReceivedAt: last,
          hasListUnsubscribe: method != UnsubscribeMethod.none,
          hasOneClickUnsubscribe: method == UnsubscribeMethod.oneClick,
          unsubscribeMethod: method,
          unsubscribeUrl: url,
          category: category,
          categoryConfidence: confidence,
          userCategoryOverride: override,
        );

    test('adds counts, widens the window and recomputes the monthly rate', () {
      final merged = InboxAnalysisEngine.mergeAggregates(
        <SenderAggregate>[
          agg(
            count: 4,
            first: DateTime.utc(2026, 8),
            last: DateTime.utc(2026, 8, 31),
          ),
        ],
        <SenderAggregate>[
          agg(
            count: 2,
            first: DateTime.utc(2026, 10, 15),
            last: DateTime.utc(2026, 10, 30),
          ),
        ],
      ).single;

      expect(merged.messageCount, 6);
      expect(merged.firstReceivedAt, DateTime.utc(2026, 8));
      expect(merged.lastReceivedAt, DateTime.utc(2026, 10, 30));
      expect(
        merged.emailsPerMonth,
        InboxAnalysisEngine.monthlyRate(
          messageCount: 6,
          firstSeen: DateTime.utc(2026, 8),
          lastSeen: DateTime.utc(2026, 10, 30),
        ),
      );
    });

    test('newest unsubscribe details win; older ones fill gaps', () {
      final merged = InboxAnalysisEngine.mergeAggregates(
        <SenderAggregate>[
          agg(
            count: 1,
            first: DateTime.utc(2026, 9),
            last: DateTime.utc(2026, 9),
            method: UnsubscribeMethod.https,
            url: 'https://news.example/old',
          ),
        ],
        <SenderAggregate>[
          agg(
            count: 1,
            first: DateTime.utc(2026, 10),
            last: DateTime.utc(2026, 10),
            method: UnsubscribeMethod.oneClick,
            url: 'https://news.example/new',
          ),
        ],
      ).single;
      expect(merged.unsubscribeMethod, UnsubscribeMethod.oneClick);
      expect(merged.unsubscribeUrl, 'https://news.example/new');

      final keptOld = InboxAnalysisEngine.mergeAggregates(
        <SenderAggregate>[
          agg(
            count: 1,
            first: DateTime.utc(2026, 9),
            last: DateTime.utc(2026, 9),
            method: UnsubscribeMethod.https,
            url: 'https://news.example/old',
          ),
        ],
        <SenderAggregate>[
          agg(
            count: 1,
            first: DateTime.utc(2026, 10),
            last: DateTime.utc(2026, 10),
          ),
        ],
      ).single;
      expect(keptOld.unsubscribeMethod, UnsubscribeMethod.https);
      expect(keptOld.unsubscribeUrl, 'https://news.example/old');
    });

    test('keeps user overrides and the more confident classification', () {
      final merged = InboxAnalysisEngine.mergeAggregates(
        <SenderAggregate>[
          agg(
            count: 9,
            first: DateTime.utc(2026, 9),
            last: DateTime.utc(2026, 9, 20),
            confidence: 0.9,
            override: SenderCategory.forums,
          ),
        ],
        <SenderAggregate>[
          agg(
            count: 1,
            first: DateTime.utc(2026, 10),
            last: DateTime.utc(2026, 10),
            category: SenderCategory.promotions,
            confidence: 0.4,
          ),
        ],
      ).single;
      expect(merged.category, SenderCategory.newsletters);
      expect(merged.categoryConfidence, 0.9);
      expect(merged.userCategoryOverride, SenderCategory.forums);
    });

    test('senders present on only one side pass through unchanged', () {
      final existingOnly = agg(
        count: 3,
        first: DateTime.utc(2026, 9),
        last: DateTime.utc(2026, 9, 9),
        key: 'domain:old.example',
      );
      final freshOnly = agg(
        count: 1,
        first: DateTime.utc(2026, 10),
        last: DateTime.utc(2026, 10),
        key: 'domain:new.example',
      );
      final merged = InboxAnalysisEngine.mergeAggregates(
        <SenderAggregate>[existingOnly],
        <SenderAggregate>[freshOnly],
      );
      expect(merged, hasLength(2));
      expect(merged, containsAll(<SenderAggregate>[existingOnly, freshOnly]));
    });

    test('analyzeAndPersist replaces without merge and merges with it',
        () async {
      final dir = await Directory.systemTemp.createTemp('offlist_merge_');
      addTearDown(() => dir.delete(recursive: true));
      final store = FileLocalDataStore(dir);
      const engine = InboxAnalysisEngine(useIsolate: false);
      MessageHeader header(int uid, int day) => MessageHeader(
            uid: uid,
            fromAddress: 'Weekly <digest@news.example>',
            subject: 'never persisted $uid',
            date: DateTime.utc(2026, 10, day),
            listId: '<weekly.news.example>',
          );

      await engine.analyzeAndPersist(
        <MessageHeader>[header(1, 1), header(2, 2)],
        aggregateStore: store,
      );
      final merged = await engine.analyzeAndPersist(
        <MessageHeader>[header(3, 3)],
        aggregateStore: store,
        mergeWithExisting: true,
      );
      expect(merged.senders.single.messageCount, 3);
      expect((await store.loadAll()).single.messageCount, 3);

      final replaced = await engine.analyzeAndPersist(
        <MessageHeader>[header(4, 4)],
        aggregateStore: store,
      );
      expect(replaced.senders.single.messageCount, 1);
      final raw =
          await File('${dir.path}/inbox_reset_state.json').readAsString();
      expect(raw, isNot(contains('never persisted')));
    });
  });
}
