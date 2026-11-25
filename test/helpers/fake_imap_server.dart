import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Scripted message record served by [FakeImapServer].
final class FakeImapMessage {
  const FakeImapMessage({
    required this.uid,
    required this.rawHeaders,
    this.bodyHeaders = 'Content-Type: text/plain; charset=utf-8\r\n\r\n',
    this.rawBody = '',
    this.flags = const <String>[],
  });

  final int uid;
  final String rawHeaders;
  final String bodyHeaders;
  final String rawBody;
  final List<String> flags;
}

/// Minimal RFC 3501 fake IMAP TCP server for unit testing [ImapReaderService].
final class FakeImapServer {
  FakeImapServer({
    this.uidValidity = 1001,
    this.messages = const <FakeImapMessage>[],
    this.acceptedUsernames,
    this.acceptedPassword = 'abcd-efgh-ijkl-mnop',
    this.authErrorMessage = '[AUTHENTICATIONFAILED] Invalid credentials',
    this.rejectCommandPrefix,
    this.rejectCommandMessage = 'Command rejected by policy',
    this.stallOnCommandPrefix,
  });

  int uidValidity;
  List<FakeImapMessage> messages;
  Set<String>? acceptedUsernames;
  String acceptedPassword;
  String authErrorMessage;
  String? rejectCommandPrefix;
  String rejectCommandMessage;
  String? stallOnCommandPrefix;

  final List<String> receivedCommands = <String>[];

  ServerSocket? _server;
  StreamSubscription<Socket>? _serverSub;
  final List<Socket> _clients = <Socket>[];
  final List<StreamSubscription<Uint8List>> _clientSubs =
      <StreamSubscription<Uint8List>>[];

  int get port => _server!.port;

  Future<void> start() async {
    _server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _serverSub = _server!.listen(_handleClient);
  }

  Future<void> stop() async {
    await _serverSub?.cancel();
    _serverSub = null;
    for (final sub in _clientSubs) {
      await sub.cancel();
    }
    _clientSubs.clear();
    for (final client in _clients) {
      await client.close();
    }
    _clients.clear();
    await _server?.close();
    _server = null;
  }

  void _handleClient(Socket socket) {
    _clients.add(socket);
    socket.add(
      utf8.encode(
        '* OK [CAPABILITY IMAP4rev1 AUTH=PLAIN] FakeIMAP ready\r\n',
      ),
    );

    final buffer = StringBuffer();
    final sub = socket.listen(
      (data) {
        buffer.write(utf8.decode(data, allowMalformed: true));
        while (true) {
          final current = buffer.toString();
          final lineEnd = current.indexOf('\r\n');
          if (lineEnd == -1) {
            break;
          }
          final line = current.substring(0, lineEnd);
          buffer
            ..clear()
            ..write(current.substring(lineEnd + 2));
          if (line.isNotEmpty) {
            _processLine(socket, line);
          }
        }
      },
      onError: (Object _) {},
    );
    _clientSubs.add(sub);
  }

  void _processLine(Socket socket, String line) {
    final firstSpace = line.indexOf(' ');
    if (firstSpace <= 0) {
      return;
    }
    final tag = line.substring(0, firstSpace);
    final command = line.substring(firstSpace + 1).trim();
    receivedCommands.add(command);

    final upper = command.toUpperCase();
    final stallPrefix = stallOnCommandPrefix?.toUpperCase();
    if (stallPrefix != null && upper.startsWith(stallPrefix)) {
      return;
    }

    final rejectPrefix = rejectCommandPrefix?.toUpperCase();
    if (rejectPrefix != null && upper.startsWith(rejectPrefix)) {
      socket.add(utf8.encode('$tag NO $rejectCommandMessage\r\n'));
      return;
    }

    if (upper.startsWith('LOGIN ')) {
      _handleLogin(socket, tag, command);
      return;
    }
    if (upper.startsWith('EXAMINE ')) {
      _handleExamine(socket, tag);
      return;
    }
    if (upper.startsWith('SELECT ')) {
      socket.add(
        utf8.encode('$tag BAD SELECT forbidden in read-only test\r\n'),
      );
      return;
    }
    if (upper.startsWith('UID SEARCH ')) {
      _handleUidSearch(socket, tag, command);
      return;
    }
    if (upper.startsWith('UID FETCH ')) {
      _handleUidFetch(socket, tag, command);
      return;
    }
    if (upper == 'LOGOUT') {
      socket.add(
        utf8.encode(
          '* BYE FakeIMAP logging out\r\n$tag OK LOGOUT completed\r\n',
        ),
      );
      unawaited(socket.close());
      return;
    }
    if (upper == 'CAPABILITY') {
      socket.add(
        utf8.encode(
          '* CAPABILITY IMAP4rev1 AUTH=PLAIN\r\n'
          '$tag OK CAPABILITY completed\r\n',
        ),
      );
      return;
    }
    socket.add(utf8.encode('$tag BAD Unsupported command\r\n'));
  }

  void _handleLogin(Socket socket, String tag, String command) {
    final args = _splitArgs(command.substring('LOGIN '.length));
    final user = args.isNotEmpty ? args[0] : '';
    final pass = args.length > 1 ? args[1] : '';
    final userOk =
        acceptedUsernames == null || acceptedUsernames!.contains(user);
    if (userOk && pass == acceptedPassword) {
      socket.add(
        utf8.encode('$tag OK [CAPABILITY IMAP4rev1] Logged in\r\n'),
      );
    } else {
      socket.add(utf8.encode('$tag NO $authErrorMessage\r\n'));
    }
  }

  void _handleExamine(Socket socket, String tag) {
    var maxUid = 0;
    for (final message in messages) {
      if (message.uid > maxUid) {
        maxUid = message.uid;
      }
    }
    final nextUid = maxUid + 1;
    final response = StringBuffer()
      ..write('* FLAGS (\\Answered \\Flagged \\Deleted \\Seen \\Draft)\r\n')
      ..write('* ${messages.length} EXISTS\r\n')
      ..write('* 0 RECENT\r\n')
      ..write('* OK [UIDVALIDITY $uidValidity]\r\n')
      ..write('* OK [UIDNEXT $nextUid]\r\n')
      ..write('$tag OK [READ-ONLY] EXAMINE completed\r\n');
    socket.add(utf8.encode(response.toString()));
  }

  static final RegExp _senderCriteria = RegExp(
    r'^(?:(HEADER List-Id)|FROM) "([^"]*)"$',
    caseSensitive: false,
  );

  void _handleUidSearch(Socket socket, String tag, String command) {
    final criteria = command.substring('UID SEARCH '.length).trim();
    final matched = <int>[];
    if (criteria.toUpperCase().startsWith('UID ')) {
      final range = criteria.substring(4).trim();
      final start = int.tryParse(range.split(':').first) ?? 0;
      final candidates = messages.where((m) => m.uid >= start).toList();
      if (candidates.isNotEmpty) {
        matched.addAll(candidates.map((m) => m.uid));
      } else if (messages.isNotEmpty) {
        // Reproduce RFC 3501 `n:*` quirk: return the highest existing UID even
        // when `n` exceeds the mailbox maximum UID.
        final uids = messages.map((m) => m.uid);
        final maxUid = uids.reduce((a, b) => a > b ? a : b);
        matched.add(maxUid);
      }
    } else if (_senderCriteria.firstMatch(criteria) case final m?) {
      // `HEADER List-Id "<value>"` or `FROM "<value>"`: substring match on the
      // corresponding raw header line, like real servers.
      final header = m.group(1) == null ? 'from' : 'list-id';
      final needle = m.group(2)!.toLowerCase();
      for (final message in messages) {
        final line = message.rawHeaders
            .split('\r\n')
            .firstWhere(
              (l) => l.toLowerCase().startsWith('$header:'),
              orElse: () => '',
            )
            .toLowerCase();
        if (line.contains(needle)) {
          matched.add(message.uid);
        }
      }
    } else {
      matched.addAll(messages.map((m) => m.uid));
    }

    if (matched.isEmpty) {
      socket.add(utf8.encode('* SEARCH\r\n$tag OK UID SEARCH completed\r\n'));
    } else {
      socket.add(
        utf8.encode(
          '* SEARCH ${matched.join(' ')}\r\n$tag OK UID SEARCH completed\r\n',
        ),
      );
    }
  }

  void _handleUidFetch(Socket socket, String tag, String command) {
    final rest = command.substring('UID FETCH '.length);
    final firstSpace = rest.indexOf(' ');
    final uidPart = rest.substring(0, firstSpace);
    final criteria = rest.substring(firstSpace + 1).toUpperCase();
    final requestedUids = _parseUidSet(uidPart);

    final out = BytesBuilder();
    for (var i = 0; i < messages.length; i++) {
      final msg = messages[i];
      if (!requestedUids.contains(msg.uid)) {
        continue;
      }
      final seqId = i + 1;
      final flagsStr = msg.flags.join(' ');
      if (criteria.contains('BODY.PEEK[TEXT]')) {
        final limitPattern = RegExp(r'BODY\.PEEK\[TEXT\]<0\.(\d+)>');
        final limitMatch = limitPattern.firstMatch(criteria);
        final rawLimit = limitMatch?.group(1);
        final maxBytes = rawLimit == null ? null : int.parse(rawLimit);
        var bodyBytes = utf8.encode(msg.rawBody);
        if (maxBytes != null && bodyBytes.length > maxBytes) {
          bodyBytes = bodyBytes.sublist(0, maxBytes);
        }
        final hdrBytes = utf8.encode(msg.bodyHeaders);
        out
          ..add(
            utf8.encode(
              '* $seqId FETCH (UID ${msg.uid} FLAGS ($flagsStr) '
              'BODY[HEADER.FIELDS (CONTENT-TYPE CONTENT-TRANSFER-ENCODING '
              'MIME-VERSION)] {${hdrBytes.length}}\r\n',
            ),
          )
          ..add(hdrBytes)
          ..add(utf8.encode(' BODY[TEXT]<0> {${bodyBytes.length}}\r\n'))
          ..add(bodyBytes)
          ..add(utf8.encode(')\r\n'));
      } else {
        final hdrBytes = utf8.encode(msg.rawHeaders);
        out
          ..add(
            utf8.encode(
              '* $seqId FETCH (UID ${msg.uid} FLAGS ($flagsStr) '
              'BODY[HEADER.FIELDS (FROM SUBJECT DATE LIST-UNSUBSCRIBE '
              'LIST-UNSUBSCRIBE-POST LIST-ID PRECEDENCE)] '
              '{${hdrBytes.length}}\r\n',
            ),
          )
          ..add(hdrBytes)
          ..add(utf8.encode(')\r\n'));
      }
    }
    out.add(utf8.encode('$tag OK UID FETCH completed\r\n'));
    socket.add(out.toBytes());
  }

  Set<int> _parseUidSet(String uidSpec) {
    final result = <int>{};
    for (final part in uidSpec.split(',')) {
      if (part.contains(':')) {
        final bounds = part.split(':');
        final start = int.tryParse(bounds[0]) ?? 0;
        final end = int.tryParse(bounds[1]) ?? start;
        for (var u = start; u <= end; u++) {
          result.add(u);
        }
      } else {
        final uid = int.tryParse(part);
        if (uid != null) {
          result.add(uid);
        }
      }
    }
    return result;
  }

  List<String> _splitArgs(String input) {
    final args = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    var escaping = false;
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (escaping) {
        current.write(ch);
        escaping = false;
      } else if (ch == r'\') {
        escaping = true;
      } else if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ' ' && !inQuotes) {
        if (current.isNotEmpty) {
          args.add(current.toString());
          current.clear();
        }
      } else {
        current.write(ch);
      }
    }
    if (current.isNotEmpty) {
      args.add(current.toString());
    }
    return args;
  }
}
