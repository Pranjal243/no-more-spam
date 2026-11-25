import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

/// A per-user token like the ones real List-Unsubscribe URLs carry.
const _recipientTag = 'RECIPIENTTAG0001';

SenderAnalysis _sender(String key, {String domain = 'news.example'}) =>
    SenderAnalysis(
      senderKey: key,
      primaryAddress: 'hello@$domain',
      senderDomain: domain,
      messageCount: 3,
      firstSeen: DateTime.utc(2026, 10),
      lastSeen: DateTime.utc(2026, 11),
      emailsPerMonth: 3,
      unsubscribeInfo: const ParsedUnsubscribe(
        bestMethod: UnsubscribeMethod.oneClick,
        knownHost: 'news.example',
      ),
      detectedCategory: SenderCategory.newsletters,
      confidence: 0.9,
      noiseContribution: 1,
    );

/// Scripted fresh headers per sender key; can throw or count concurrency.
final class _FakeSource implements FreshUnsubscribeSource {
  final Map<String, Object? Function()> bySender = {};
  int inFlight = 0;
  int maxInFlight = 0;
  final List<String> fetched = <String>[];

  @override
  Future<ParsedUnsubscribe?> fetch(SenderAnalysis sender) async {
    fetched.add(sender.senderKey);
    inFlight++;
    maxInFlight = inFlight > maxInFlight ? inFlight : maxInFlight;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    inFlight--;
    final value = bySender[sender.senderKey]!();
    if (value is Exception || value is Error) {
      throw value!;
    }
    return value as ParsedUnsubscribe?;
  }
}

final class _FakeLinkOpener implements LinkOpener {
  _FakeLinkOpener() : succeeds = true;
  final bool succeeds;
  final List<Uri> opened = <Uri>[];
  @override
  Future<bool> openInAppBrowser(Uri url) async {
    opened.add(url);
    return succeeds;
  }
}

final class _FakeMailtoOpener implements MailtoOpener {
  _FakeMailtoOpener({this.succeeds = true});
  final bool succeeds;
  final List<Uri> opened = <Uri>[];
  @override
  Future<bool> openMailto(Uri mailto) async {
    opened.add(mailto);
    return succeeds;
  }
}

final class _CapQuota implements UnsubscribeQuota {
  const _CapQuota(this.cap);
  final int cap;
  @override
  int allowedCount(int requested) => cap < requested ? cap : requested;
}

/// One-click target on the local fake server. The parser (tested
/// separately) only accepts https, so this is built directly.
ParsedUnsubscribe _oneClickTo(Uri url) => ParsedUnsubscribe(
      bestMethod: UnsubscribeMethod.oneClick,
      httpsUrls: <Uri>[url],
      hasOneClickPost: true,
    );

ParsedUnsubscribe _parsed(String listUnsubscribe, {bool post = false}) =>
    parseListUnsubscribe(
      listUnsubscribe,
      post ? 'List-Unsubscribe=One-Click' : null,
    );

void main() {
  setUpAll(() => HttpOverrides.global = null);

  group('chooseUnsubscribeAction', () {
    test('one-click needs both an https URL and List-Unsubscribe-Post', () {
      expect(
        chooseUnsubscribeAction(
          _parsed('<https://u.example/x>', post: true),
        ).action,
        UnsubscribeAction.oneClick,
      );
      expect(
        chooseUnsubscribeAction(_parsed('<https://u.example/x>')).action,
        UnsubscribeAction.openLink,
      );
    });

    test('https link beats mailto; mailto beats nothing', () {
      expect(
        chooseUnsubscribeAction(
          _parsed('<mailto:stop@u.example>, <https://u.example/x>'),
        ).action,
        UnsubscribeAction.openLink,
      );
      final mail = chooseUnsubscribeAction(_parsed('<mailto:stop@u.example>'));
      expect(mail.action, UnsubscribeAction.openEmail);
      expect(mail.target!.scheme, 'mailto');
      expect(
        chooseUnsubscribeAction(ParsedUnsubscribe.none).action,
        UnsubscribeAction.unavailable,
      );
    });

    test('a POST header with only a mailto target is not one-click', () {
      expect(
        chooseUnsubscribeAction(
          _parsed('<mailto:stop@u.example>', post: true),
        ).action,
        UnsubscribeAction.openEmail,
      );
    });

    test('http (not https) links are ignored', () {
      expect(
        chooseUnsubscribeAction(_parsed('<http://u.example/x>', post: true))
            .action,
        UnsubscribeAction.unavailable,
      );
    });
  });

  group('UnsubscribeSession', () {
    late HttpServer server;
    late List<String> serverPaths;
    late _FakeSource source;
    late List<Map<String, UnsubscribeRecord>> stored;
    late List<String> printed;

    Uri serverUrl(String path) =>
        Uri.parse('http://127.0.0.1:${server.port}$path?u=$_recipientTag');

    setUp(() async {
      serverPaths = <String>[];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        serverPaths.add(request.uri.path);
        await request.drain<void>();
        request.response.statusCode = request.uri.path == '/fail' ? 500 : 200;
        await request.response.close();
      });
      source = _FakeSource();
      stored = <Map<String, UnsubscribeRecord>>[];
      printed = <String>[];
    });

    tearDown(() => server.close(force: true));

    UnsubscribeSession session(
      List<SenderAnalysis> senders, {
      LinkOpener? linkOpener,
      MailtoOpener? mailtoOpener,
      UnsubscribeQuota quota = const UnlimitedUnsubscribeQuota(),
    }) =>
        UnsubscribeSession(
          senders: senders,
          source: source,
          onRecords: (records) async => stored.add(records),
          oneClickClient: OneClickUnsubscribeClient(
            timeout: const Duration(seconds: 2),
            allowLoopbackHttpForTesting: true,
          ),
          linkOpener: linkOpener ?? _FakeLinkOpener(),
          mailtoOpener: mailtoOpener ?? _FakeMailtoOpener(),
          quota: quota,
          spacing: const Duration(milliseconds: 10),
          now: () => DateTime.utc(2026, 11, 25, 10),
        );

    /// Runs [body] capturing print/debugPrint so tests can assert no URL is
    /// ever logged.
    Future<T> capturingLogs<T>(Future<T> Function() body) {
      final previous = debugPrint;
      debugPrint = (message, {wrapWidth}) => printed.add(message ?? '');
      return runZoned(
        body,
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => printed.add(line),
        ),
      ).whenComplete(() => debugPrint = previous);
    }

    test('runs each method and reports honest statuses', () async {
      // Fresh headers point at the fake server for the one-click cases.
      source.bySender.addAll(<String, Object? Function()>{
        'oneclick': () => _oneClickTo(serverUrl('/ok')),
        'rejected': () => _oneClickTo(serverUrl('/fail')),
        'link': () =>
            _parsed('<https://links.shop.example/u?u=$_recipientTag>'),
        'email': () =>
            _parsed('<mailto:unsub-$_recipientTag@lists.mail.example>'),
        'gone': () => null,
        'nooption': () => ParsedUnsubscribe.none,
        'offline': () => const SocketException('offline'),
      });

      final links = _FakeLinkOpener();
      final mail = _FakeMailtoOpener(succeeds: false);
      final run = session(
        <String>[
          'oneclick',
          'rejected',
          'link',
          'email',
          'gone',
          'nooption',
          'offline',
        ].map(_sender).toList(),
        linkOpener: links,
        mailtoOpener: mail,
      );
      addTearDown(run.dispose);

      await capturingLogs(run.run);

      UnsubscribeTask task(String key) =>
          run.tasks.firstWhere((t) => t.sender.senderKey == key);

      // 2xx = Requested (not done), with the request time.
      expect(task('oneclick').record.status, UnsubscribeStatus.requested);
      expect(
        task('oneclick').record.requestedAt,
        DateTime.utc(2026, 11, 25, 10),
      );
      expect(task('rejected').record.status, UnsubscribeStatus.needsAttention);
      expect(
        task('rejected').record.reason,
        UnsubscribeAttentionReason.serverRejected,
      );
      expect(task('rejected').record.httpStatus, 500);
      expect(
        task('gone').record.reason,
        UnsubscribeAttentionReason.noUnsubscribeOption,
      );
      expect(
        task('nooption').record.reason,
        UnsubscribeAttentionReason.noUnsubscribeOption,
      );
      expect(
        task('offline').record.reason,
        UnsubscribeAttentionReason.headersUnavailable,
      );

      // Link and email wait for the user, showing the host only.
      expect(task('link').readyToOpen, isTrue);
      expect(task('link').host, 'links.shop.example');
      expect(task('email').readyToOpen, isTrue);
      expect(task('email').host, 'lists.mail.example');
      expect(links.opened, isEmpty, reason: 'never opened without a tap');

      await capturingLogs(() => run.open(task('link')));
      expect(task('link').record.status, UnsubscribeStatus.openedLink);
      expect(links.opened.single.host, 'links.shop.example');

      await capturingLogs(() => run.open(task('email')));
      expect(task('email').record.status, UnsubscribeStatus.needsAttention);
      expect(
        task('email').record.reason,
        UnsubscribeAttentionReason.couldNotOpen,
      );

      expect(serverPaths, unorderedEquals(<String>['/ok', '/fail']));

      // Nothing passed on for storage or logged carries a URL or token.
      final storedJson = jsonEncode(<Object?>[
        for (final batch in stored)
          for (final record in batch.values) record.toJson(),
      ]);
      expect(storedJson, isNot(contains('://')));
      expect(storedJson, isNot(contains(_recipientTag)));
      expect(
        printed.where((l) => l.contains(_recipientTag) || l.contains('://')),
        isEmpty,
      );

      // Pending was stored first for every sender.
      expect(
        stored.first.values.map((r) => r.status).toSet(),
        <UnsubscribeStatus>{UnsubscribeStatus.pending},
      );
      expect(stored.first.keys, hasLength(7));
    });

    test('processes at most two senders at a time', () async {
      for (var i = 0; i < 6; i++) {
        source.bySender['s$i'] = () => ParsedUnsubscribe.none;
      }
      final run = session(
        <SenderAnalysis>[for (var i = 0; i < 6; i++) _sender('s$i')],
      );
      addTearDown(run.dispose);
      await run.run();
      expect(source.fetched, hasLength(6));
      expect(source.maxInFlight, lessThanOrEqualTo(2));
    });

    test('quota hook: senders over the cap are not processed', () async {
      source.bySender.addAll(<String, Object? Function()>{
        'a': () => ParsedUnsubscribe.none,
        'b': () => ParsedUnsubscribe.none,
      });
      final run = session(
        <SenderAnalysis>[_sender('a'), _sender('b')],
        quota: const _CapQuota(1),
      );
      addTearDown(run.dispose);
      await run.run();
      expect(source.fetched, <String>['a']);
      expect(run.tasks.last.deferredByQuota, isTrue);
      expect(run.tasks.last.record.status, UnsubscribeStatus.pending);
    });

    test('retry after a failed header fetch', () async {
      var attempts = 0;
      source.bySender['x'] = () => ++attempts == 1
          ? const SocketException('offline')
          : _oneClickTo(serverUrl('/ok'));
      final run = session(<SenderAnalysis>[_sender('x')]);
      addTearDown(run.dispose);

      await run.run();
      expect(
        run.tasks.single.record.reason,
        UnsubscribeAttentionReason.headersUnavailable,
      );

      await run.retry(run.tasks.single);
      expect(run.tasks.single.record.status, UnsubscribeStatus.requested);
    });

    test('disposing drops the in-memory targets', () async {
      source.bySender['link'] =
          () => _parsed('<https://links.shop.example/u?u=$_recipientTag>');
      final run = session(<SenderAnalysis>[_sender('link')]);
      await run.run();
      expect(run.tasks.single.readyToOpen, isTrue);
      run.dispose();
      expect(run.tasks.single.readyToOpen, isFalse);
      expect(await run.open(run.tasks.single), isFalse);
    });
  });
}
