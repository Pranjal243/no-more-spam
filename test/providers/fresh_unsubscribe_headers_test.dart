import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/providers/providers.dart';

import '../helpers/fake_imap_server.dart';

String _headers({
  required String from,
  required String date,
  String? listId,
  String? unsubscribe,
  String? post,
}) =>
    '${<String>[
      'From: $from',
      'Subject: Secret subject never needed',
      'Date: $date',
      if (listId != null) 'List-Id: $listId',
      if (unsubscribe != null) 'List-Unsubscribe: $unsubscribe',
      if (post != null) 'List-Unsubscribe-Post: $post',
    ].join('\r\n')}\r\n\r\n';

void main() {
  late FakeImapServer server;

  setUp(() async {
    server = FakeImapServer(
      messages: <FakeImapMessage>[
        FakeImapMessage(
          uid: 10,
          rawHeaders: _headers(
            from: 'News <news@digest.example>',
            date: 'Mon, 02 Nov 2026 09:00:00 +0000',
            listId: 'Weekly <weekly.digest.example>',
            unsubscribe: '<https://digest.example/old>',
          ),
        ),
        FakeImapMessage(
          uid: 30,
          rawHeaders: _headers(
            from: 'News <news@digest.example>',
            date: 'Mon, 23 Nov 2026 09:00:00 +0000',
            listId: 'Weekly <weekly.digest.example>',
            unsubscribe: '<https://digest.example/new?t=abc123>',
            post: 'List-Unsubscribe=One-Click',
          ),
        ),
        FakeImapMessage(
          uid: 20,
          rawHeaders: _headers(
            from: 'Shop <deals@shop.example>',
            date: 'Tue, 10 Nov 2026 09:00:00 +0000',
            unsubscribe: '<mailto:stop@shop.example?subject=stop>',
          ),
        ),
      ],
    );
    await server.start();
  });

  tearDown(() => server.stop());

  ImapReaderService service() => ImapReaderService(
        config: ImapConfig(
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
          useSsl: false,
          email: 'user@example.com',
          appPassword: 'abcd-efgh-ijkl-mnop',
        ),
      );

  test('returns the newest message of a list, read-only', () async {
    final header = await service().fetchLatestUnsubscribeHeaders(
      listId: 'weekly.digest.example',
    );

    expect(header, isNotNull);
    expect(header!.uid, 30);
    expect(header.listUnsubscribe, contains('digest.example/new'));
    expect(header.listUnsubscribePost, 'List-Unsubscribe=One-Click');

    final commands = server.receivedCommands.map((c) => c.toUpperCase());
    expect(commands.any((c) => c.startsWith('EXAMINE')), isTrue);
    expect(commands.any((c) => c.contains('BODY.PEEK[HEADER.FIELDS')), isTrue);
    for (final forbidden in <String>[
      'SELECT',
      'STORE',
      'EXPUNGE',
      'APPEND',
      'COPY',
      'MOVE',
      'SUBJECT',
      'BODY[',
    ]) {
      expect(
        commands.where((c) => c.contains(forbidden)),
        isEmpty,
        reason: 'must not send $forbidden',
      );
    }
  });

  test('matches by sender domain when there is no List-Id', () async {
    final header =
        await service().fetchLatestUnsubscribeHeaders(from: 'shop.example');
    expect(header!.uid, 20);
    expect(header.listUnsubscribe, startsWith('<mailto:'));
  });

  test('returns null when nothing from the sender remains', () async {
    expect(
      await service().fetchLatestUnsubscribeHeaders(from: 'gone.example'),
      isNull,
    );
  });

  test('rejects unsafe search values before connecting', () async {
    for (final value in <String>[
      'a" OR ALL "',
      'x\r\nA1 DELETE INBOX',
      'name with space',
      '',
    ]) {
      expect(
        () => service().fetchLatestUnsubscribeHeaders(from: value),
        throwsArgumentError,
        reason: value,
      );
    }
    expect(server.receivedCommands, isEmpty);
  });
}
