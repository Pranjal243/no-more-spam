import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/unsubscribe/one_click_client.dart';

/// Recorded request on the fake server.
final class _Seen {
  _Seen(this.method, this.path, this.headers, this.body);
  final String method;
  final String path;
  final HttpHeaders headers;
  final String body;
}

/// Local fake HTTP server; handlers are keyed by path.
final class _FakeServer {
  late HttpServer _server;
  final List<_Seen> seen = <_Seen>[];
  final Map<String, Future<void> Function(HttpRequest)> routes = {};

  Uri url(String path) => Uri.parse('http://127.0.0.1:${_server.port}$path');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      seen.add(_Seen(request.method, request.uri.path, request.headers, body));
      final handler = routes[request.uri.path];
      if (handler == null) {
        request.response.statusCode = 404;
      } else {
        await handler(request);
      }
      await request.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);
}

Future<void> Function(HttpRequest) _status(int code) =>
    (request) async => request.response.statusCode = code;

Future<void> Function(HttpRequest) _redirect(int code, String location) =>
    (request) async {
      request.response
        ..statusCode = code
        ..headers.set(HttpHeaders.locationHeader, location)
        ..headers.set(HttpHeaders.setCookieHeader, 'session=abc; Path=/');
    };

void main() {
  late _FakeServer server;
  OneClickUnsubscribeClient client({
    Duration timeout = const Duration(seconds: 2),
  }) =>
      OneClickUnsubscribeClient(
        timeout: timeout,
        allowLoopbackHttpForTesting: true,
      );

  // flutter_test answers every HttpClient request with 400 to block network
  // access; these tests only talk to their own loopback server.
  setUpAll(() => HttpOverrides.global = null);

  setUp(() async {
    server = _FakeServer();
    await server.start();
  });
  tearDown(() => server.stop());

  test('POSTs exactly the RFC 8058 body with no identifying headers', () async {
    server.routes['/u'] = _status(200);

    final outcome = await client().send(server.url('/u'));

    expect(outcome.result, OneClickResult.accepted);
    expect(outcome.httpStatus, 200);
    final request = server.seen.single;
    expect(request.method, 'POST');
    expect(request.body, 'List-Unsubscribe=One-Click');
    expect(
      request.headers.contentType?.mimeType,
      'application/x-www-form-urlencoded',
    );
    expect(request.headers.value(HttpHeaders.userAgentHeader), isNull);
    expect(request.headers.value(HttpHeaders.cookieHeader), isNull);
    expect(request.headers.value(HttpHeaders.refererHeader), isNull);
    expect(request.headers.value(HttpHeaders.authorizationHeader), isNull);
  });

  test('any 2xx is accepted (requested, not done)', () async {
    server.routes['/u'] = _status(202);
    expect(
      (await client().send(server.url('/u'))).result,
      OneClickResult.accepted,
    );
  });

  test('a 4xx/5xx is rejected with its status code', () async {
    server.routes['/u'] = _status(410);
    final outcome = await client().send(server.url('/u'));
    expect(outcome.result, OneClickResult.rejected);
    expect(outcome.httpStatus, 410);
  });

  test('307/308 repeat the POST; 302 continues with GET; no cookies kept',
      () async {
    server.routes['/a'] = _redirect(307, '/b');
    server.routes['/b'] = _redirect(308, '/c');
    server.routes['/c'] = _redirect(302, '/done');
    server.routes['/done'] = _status(200);

    final outcome = await client().send(server.url('/a'));

    expect(outcome.result, OneClickResult.accepted);
    expect(server.seen.map((s) => '${s.method} ${s.path}'), <String>[
      'POST /a',
      'POST /b',
      'POST /c',
      'GET /done',
    ]);
    expect(server.seen[1].body, 'List-Unsubscribe=One-Click');
    for (final request in server.seen) {
      expect(request.headers.value(HttpHeaders.cookieHeader), isNull);
    }
  });

  test('stops after 3 redirects', () async {
    server.routes['/1'] = _redirect(307, '/2');
    server.routes['/2'] = _redirect(307, '/3');
    server.routes['/3'] = _redirect(307, '/4');
    server.routes['/4'] = _redirect(307, '/5');
    server.routes['/5'] = _status(200);

    final outcome = await client().send(server.url('/1'));

    expect(outcome.result, OneClickResult.tooManyRedirects);
    expect(server.seen.map((s) => s.path), <String>['/1', '/2', '/3', '/4']);
  });

  test('refuses a redirect that leaves HTTPS', () async {
    server.routes['/u'] = _redirect(307, 'http://example.com/unsub');
    final outcome = await client().send(server.url('/u'));
    expect(outcome.result, OneClickResult.insecureTarget);
    expect(server.seen, hasLength(1));
  });

  test('times out quickly when the server does not answer', () async {
    final release = Completer<void>();
    addTearDown(() => release.isCompleted ? null : release.complete());
    server.routes['/slow'] = (request) => release.future;

    final stopwatch = Stopwatch()..start();
    final outcome = await client(timeout: const Duration(milliseconds: 300))
        .send(server.url('/slow'));

    expect(outcome.result, OneClickResult.noResponse);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 3)));
  });

  test('a refused connection is reported as no response', () async {
    final url = server.url('/u');
    await server.stop();
    final outcome = await client().send(url);
    expect(outcome.result, OneClickResult.noResponse);
  });

  test('without the test switch, plain HTTP is never contacted', () async {
    server.routes['/u'] = _status(200);
    final outcome = await OneClickUnsubscribeClient().send(server.url('/u'));
    expect(outcome.result, OneClickResult.insecureTarget);
    expect(server.seen, isEmpty);
  });
}
