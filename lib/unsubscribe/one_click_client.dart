import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Result of one RFC 8058 one-click request. Holds codes only, never the
/// target URL, so it is safe to store, show and log.
enum OneClickResult {
  /// The server answered 2xx: the request was accepted (requested, not done).
  accepted,

  /// The server answered with a non-2xx, non-redirect status.
  rejected,

  /// No answer in time, or the connection failed.
  noResponse,

  /// More than the allowed number of redirects.
  tooManyRedirects,

  /// The target or a redirect was not HTTPS.
  insecureTarget,
}

/// Outcome of [OneClickUnsubscribeClient.send].
@immutable
final class OneClickOutcome {
  /// Creates a [OneClickOutcome].
  const OneClickOutcome(this.result, {this.httpStatus});

  /// What happened.
  final OneClickResult result;

  /// Final HTTP status code, when the server answered.
  final int? httpStatus;
}

/// Sends one RFC 8058 one-click request (implemented by
/// [OneClickUnsubscribeClient]; faked in widget tests).
abstract interface class OneClickRequester {
  /// Sends the request to [target] and reports the outcome.
  Future<OneClickOutcome> send(Uri target);
}

/// Sends RFC 8058 one-click unsubscribe requests.
///
/// - HTTPS only, for the target and every redirect.
/// - `POST` with body `List-Unsubscribe=One-Click` and content type
///   `application/x-www-form-urlencoded`. 307/308 redirects repeat the POST;
///   301/302/303 continue with GET, as browsers do.
/// - At most [maxRedirects] redirects and a [timeout] per step.
/// - No cookies are stored or sent, and no identifying headers: the
///   User-Agent header is removed and nothing else is added.
/// - Response bodies are discarded unread.
final class OneClickUnsubscribeClient implements OneClickRequester {
  /// Creates a [OneClickUnsubscribeClient].
  OneClickUnsubscribeClient({
    this.timeout = const Duration(seconds: 8),
    this.maxRedirects = 3,
    HttpClient Function()? httpClientFactory,
    @visibleForTesting bool allowLoopbackHttpForTesting = false,
  })  : _httpClientFactory = httpClientFactory ?? HttpClient.new,
        _allowLoopbackHttp = allowLoopbackHttpForTesting;

  /// Time allowed for each connection, request and response.
  final Duration timeout;

  /// Maximum number of redirects to follow.
  final int maxRedirects;

  final HttpClient Function() _httpClientFactory;
  final bool _allowLoopbackHttp;

  /// RFC 8058 request body.
  static const String oneClickBody = 'List-Unsubscribe=One-Click';

  bool _isAllowed(Uri uri) {
    if (uri.host.isEmpty) {
      return false;
    }
    if (uri.scheme == 'https') {
      return true;
    }
    // Tests only: plain HTTP to a local fake server. Never in the app.
    return _allowLoopbackHttp &&
        uri.scheme == 'http' &&
        (uri.host == '127.0.0.1' || uri.host == 'localhost');
  }

  /// Sends the one-click request to [target].
  @override
  Future<OneClickOutcome> send(Uri target) async {
    var uri = target;
    var method = 'POST';
    for (var hop = 0; hop <= maxRedirects; hop++) {
      if (!_isAllowed(uri)) {
        return const OneClickOutcome(OneClickResult.insecureTarget);
      }
      final client = _httpClientFactory()
        ..userAgent = null
        ..connectionTimeout = timeout
        ..idleTimeout = timeout;
      try {
        final request = await client.openUrl(method, uri).timeout(timeout);
        request
          ..followRedirects = false
          ..persistentConnection = false;
        if (method == 'POST') {
          request.headers.contentType = ContentType(
            'application',
            'x-www-form-urlencoded',
            charset: 'utf-8',
          );
          request.write(oneClickBody);
        }
        final response = await request.close().timeout(timeout);
        final status = response.statusCode;
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>().timeout(timeout);

        if (_isRedirect(status)) {
          if (location == null || location.isEmpty) {
            return OneClickOutcome(OneClickResult.rejected, httpStatus: status);
          }
          final next = uri.resolve(location);
          if (status != HttpStatus.temporaryRedirect &&
              status != HttpStatus.permanentRedirect) {
            method = 'GET';
          }
          uri = next;
          continue;
        }
        if (status >= 200 && status < 300) {
          return OneClickOutcome(OneClickResult.accepted, httpStatus: status);
        }
        return OneClickOutcome(OneClickResult.rejected, httpStatus: status);
      } on TimeoutException {
        return const OneClickOutcome(OneClickResult.noResponse);
      } on IOException {
        // Includes socket, HTTP and TLS handshake failures.
        return const OneClickOutcome(OneClickResult.noResponse);
      } finally {
        client.close(force: true);
      }
    }
    return const OneClickOutcome(OneClickResult.tooManyRedirects);
  }

  static bool _isRedirect(int status) =>
      status == HttpStatus.movedPermanently ||
      status == HttpStatus.found ||
      status == HttpStatus.seeOther ||
      status == HttpStatus.temporaryRedirect ||
      status == HttpStatus.permanentRedirect;
}
