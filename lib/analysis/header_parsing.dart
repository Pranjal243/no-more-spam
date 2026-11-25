import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/models/unsubscribe_method.dart';

/// Normalized identity extracted from `From` address and display-name headers.
@immutable
final class SenderIdentity {
  /// Creates a [SenderIdentity].
  const SenderIdentity({
    required this.address,
    required this.domain,
    this.displayName,
  });

  /// Normalized lowercase email address (or raw trimmed string if malformed).
  final String address;

  /// Normalized lowercase domain part, or empty string if missing/malformed.
  final String domain;

  /// Decoded display name when available and distinct from [address].
  final String? displayName;
}

/// Parsed unsubscribe options extracted from `List-Unsubscribe` headers.
@immutable
final class ParsedUnsubscribe {
  /// Creates a [ParsedUnsubscribe].
  const ParsedUnsubscribe({
    required this.bestMethod,
    this.httpsUrls = const <Uri>[],
    this.mailtoUris = const <Uri>[],
    this.hasOneClickPost = false,
    this.knownHost,
  });

  /// Empty result when no valid `List-Unsubscribe` header exists.
  static const ParsedUnsubscribe none = ParsedUnsubscribe(
    bestMethod: UnsubscribeMethod.none,
  );

  /// Preferred unsubscribe method (`oneClick` > `https` > `mailto` > `none`).
  final UnsubscribeMethod bestMethod;

  /// Validated `https://` unsubscribe URLs in header order.
  final List<Uri> httpsUrls;

  /// Validated `mailto:` unsubscribe URIs in header order.
  final List<Uri> mailtoUris;

  /// Whether a valid RFC 8058 `List-Unsubscribe=One-Click` post signal matched.
  final bool hasOneClickPost;

  /// Preferred `https://` URL when available.
  Uri? get primaryHttpsUrl => httpsUrls.isEmpty ? null : httpsUrls.first;

  /// Preferred `mailto:` URI when available.
  Uri? get primaryMailtoUri => mailtoUris.isEmpty ? null : mailtoUris.first;

  /// Whether any valid `List-Unsubscribe` option exists.
  bool get hasAny => bestMethod != UnsubscribeMethod.none;

  /// Whether RFC 8058 one-click unsubscribe is supported.
  bool get isOneClick => bestMethod == UnsubscribeMethod.oneClick;

  /// Host restored from storage when the full targets are no longer known.
  final String? knownHost;

  /// Host of the preferred unsubscribe target: the `https` host, or the mail
  /// domain for `mailto`. The only part of a target that may be persisted or
  /// shown: full URLs and addresses often carry per-user tokens.
  String? get targetHost {
    final known = knownHost;
    if (known != null && known.isNotEmpty) {
      return known;
    }
    final httpsHost = primaryHttpsUrl?.host;
    final mailHost = unsubscribeMailtoDomain(primaryMailtoUri);
    if (bestMethod == UnsubscribeMethod.mailto) {
      return mailHost ?? _nonEmptyLower(httpsHost);
    }
    return _nonEmptyLower(httpsHost) ?? mailHost;
  }
}

/// Lower-cased domain of a `mailto:` unsubscribe [uri] (never the address).
String? unsubscribeMailtoDomain(Uri? uri) {
  if (uri == null) {
    return null;
  }
  final address = Uri.decodeComponent(uri.path);
  final at = address.lastIndexOf('@');
  if (at < 0 || at == address.length - 1) {
    return null;
  }
  return address.substring(at + 1).toLowerCase();
}

String? _nonEmptyLower(String? value) =>
    value == null || value.isEmpty ? null : value.toLowerCase();

final RegExp _encodedWordPattern = RegExp(
  r'=\?([A-Za-z0-9\-_]+)\?([BbQq])\?([^?\s]*)\?=',
);

final RegExp _betweenEncodedWordsPattern = RegExp(
  r'(\?=[ \t\r\n]+=\?)',
);

final RegExp _emailBracketPattern = RegExp(r'<([^<>\s]+@[^<>\s]+)>');

final RegExp _bareEmailPattern = RegExp(
  r'^[A-Za-z0-9.!#$%&’*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
);

final RegExp _oneClickPostPattern = RegExp(
  r'(?:^|[;\s])list-unsubscribe\s*=\s*one-click(?:$|[;\s])',
  caseSensitive: false,
);

/// Decodes RFC 2047 encoded-words (`=?charset?B/Q?...?=`) safely.
///
/// Adjacent encoded-words separated only by whitespace have the separator
/// collapsed before decoding UTF-8/ISO-8859-1 byte sequences. Malformed tokens
/// never throw and preserve readable fallback text.
String decodeMimeEncodedHeader(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return '';
  }

  final collapsed = trimmed.replaceAllMapped(
    _betweenEncodedWordsPattern,
    (_) => '?==?',
  );
  final matches = _encodedWordPattern.allMatches(collapsed).toList();
  if (matches.isEmpty) {
    return _stripQuotes(trimmed);
  }

  final buffer = StringBuffer();
  var cursor = 0;
  var pendingBytes = <int>[];
  String? pendingCharset;

  void flushBytes() {
    if (pendingBytes.isEmpty) {
      return;
    }
    buffer.write(_decodeBytes(pendingBytes, pendingCharset ?? 'utf-8'));
    pendingBytes = <int>[];
    pendingCharset = null;
  }

  for (final match in matches) {
    if (match.start > cursor) {
      flushBytes();
      buffer.write(collapsed.substring(cursor, match.start));
    }
    final charset = match.group(1)!.toLowerCase();
    final encoding = match.group(2)!.toUpperCase();
    final payload = match.group(3)!;

    final decodedBytes = encoding == 'B'
        ? _decodeBase64Safe(payload)
        : _decodeQuotedPrintableBytes(payload);
    if (decodedBytes == null) {
      flushBytes();
      buffer.write(match.group(0));
    } else {
      if (pendingCharset != null && pendingCharset != charset) {
        flushBytes();
      }
      pendingCharset = charset;
      pendingBytes.addAll(decodedBytes);
    }
    cursor = match.end;
  }

  flushBytes();
  if (cursor < collapsed.length) {
    buffer.write(collapsed.substring(cursor));
  }
  return _stripQuotes(buffer.toString().trim());
}

/// Extracts normalized address, domain, and decoded display name.
SenderIdentity parseSenderIdentity(
  String rawFromAddress,
  String? rawDisplayName,
) {
  final unfoldedFrom = rawFromAddress.replaceAll(RegExp(r'\s+'), ' ').trim();
  var email = unfoldedFrom;
  String? extractedName;

  final bracketMatch = _emailBracketPattern.firstMatch(unfoldedFrom);
  if (bracketMatch != null) {
    email = bracketMatch.group(1)!.trim();
    final leading = unfoldedFrom.substring(0, bracketMatch.start).trim();
    if (leading.isNotEmpty) {
      final decodedLeading = decodeMimeEncodedHeader(leading);
      if (decodedLeading.isNotEmpty) {
        extractedName = decodedLeading;
      }
    }
  } else if (email.startsWith('<') && email.endsWith('>') && email.length > 2) {
    email = email.substring(1, email.length - 1).trim();
  }

  email = email.toLowerCase();
  var domain = '';
  final atIndex = email.indexOf('@');
  if (atIndex > 0 && atIndex == email.lastIndexOf('@')) {
    var candidate = email.substring(atIndex + 1).trim();
    while (candidate.endsWith('.')) {
      candidate = candidate.substring(0, candidate.length - 1);
    }
    if (candidate.isNotEmpty &&
        !candidate.startsWith('.') &&
        !candidate.contains(' ') &&
        candidate.contains('.')) {
      domain = candidate;
    }
  }

  String? cleanDisplayName;
  if (rawDisplayName != null && rawDisplayName.trim().isNotEmpty) {
    final decoded = decodeMimeEncodedHeader(rawDisplayName);
    if (decoded.isNotEmpty && decoded.toLowerCase() != email) {
      cleanDisplayName = decoded;
    }
  } else if (extractedName != null && extractedName.toLowerCase() != email) {
    cleanDisplayName = extractedName;
  }

  return SenderIdentity(
    address: email,
    domain: domain,
    displayName: cleanDisplayName,
  );
}

/// Normalizes an RFC 2919 `List-Id` header into its canonical identifier.
String? normalizeListId(String? rawListId) {
  if (rawListId == null) {
    return null;
  }
  final unfolded = rawListId.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (unfolded.isEmpty) {
    return null;
  }

  String candidate;
  final start = unfolded.indexOf('<');
  final end = unfolded.lastIndexOf('>');
  if (start >= 0 && end > start) {
    candidate = unfolded.substring(start + 1, end).trim();
  } else if (start >= 0 || end >= 0) {
    return null;
  } else {
    candidate = unfolded;
  }

  candidate = candidate.toLowerCase();
  if (candidate.isEmpty ||
      candidate.contains(' ') ||
      candidate.contains('<') ||
      candidate.contains('>') ||
      !candidate.contains('.')) {
    return null;
  }
  return candidate;
}

/// Computes the canonical grouping key by `List-Id` and sender domain.
String groupKeyFor({
  required String domain,
  required String? listId,
  required String address,
}) {
  if (listId != null && listId.isNotEmpty) {
    return 'list:$listId';
  }
  if (domain.isNotEmpty) {
    return 'domain:$domain';
  }
  return 'address:${address.toLowerCase()}';
}

/// Parses `List-Unsubscribe` and `List-Unsubscribe-Post` values safely.
///
/// Prefers `oneClick` > `https` > `mailto` > `none`. Ignores malformed
/// entries, insecure `http://` links, and non-actionable schemes.
ParsedUnsubscribe parseListUnsubscribe(
  String? listUnsubscribe,
  String? listUnsubscribePost,
) {
  if (listUnsubscribe == null || listUnsubscribe.trim().isEmpty) {
    return ParsedUnsubscribe.none;
  }

  final tokens = _splitHeaderUriTokens(listUnsubscribe);
  final httpsUrls = <Uri>[];
  final mailtoUris = <Uri>[];
  final seen = <String>{};

  for (final token in tokens) {
    final clean = token.trim();
    if (clean.isEmpty) {
      continue;
    }
    final uri = Uri.tryParse(clean);
    if (uri == null) {
      continue;
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https') {
      if (uri.hasAuthority &&
          uri.host.isNotEmpty &&
          uri.host.contains('.') &&
          !uri.host.contains(' ')) {
        final key = uri.toString();
        if (seen.add(key)) {
          httpsUrls.add(uri);
        }
      }
    } else if (scheme == 'mailto') {
      final recipient = uri.path.trim();
      if (_bareEmailPattern.hasMatch(recipient)) {
        final key = uri.toString();
        if (seen.add(key)) {
          mailtoUris.add(uri);
        }
      }
    }
  }

  final hasOneClick = listUnsubscribePost != null &&
      _oneClickPostPattern.hasMatch(listUnsubscribePost);
  final bestMethod = _resolveBestMethod(
    hasHttps: httpsUrls.isNotEmpty,
    hasMailto: mailtoUris.isNotEmpty,
    hasOneClick: hasOneClick,
  );

  if (bestMethod == UnsubscribeMethod.none) {
    return ParsedUnsubscribe.none;
  }

  return ParsedUnsubscribe(
    bestMethod: bestMethod,
    httpsUrls: List<Uri>.unmodifiable(httpsUrls),
    mailtoUris: List<Uri>.unmodifiable(mailtoUris),
    hasOneClickPost: hasOneClick && httpsUrls.isNotEmpty,
  );
}

/// Merges unsubscribe capabilities across all messages of one sender group.
ParsedUnsubscribe mergeParsedUnsubscribe(List<ParsedUnsubscribe> items) {
  final httpsUrls = <Uri>[];
  final mailtoUris = <Uri>[];
  final seen = <String>{};
  var hasOneClickPost = false;

  for (final item in items) {
    for (final uri in item.httpsUrls) {
      if (seen.add(uri.toString())) {
        httpsUrls.add(uri);
      }
    }
    for (final uri in item.mailtoUris) {
      if (seen.add(uri.toString())) {
        mailtoUris.add(uri);
      }
    }
    if (item.hasOneClickPost) {
      hasOneClickPost = true;
    }
  }

  final bestMethod = _resolveBestMethod(
    hasHttps: httpsUrls.isNotEmpty,
    hasMailto: mailtoUris.isNotEmpty,
    hasOneClick: hasOneClickPost,
  );

  if (bestMethod == UnsubscribeMethod.none) {
    return ParsedUnsubscribe.none;
  }

  return ParsedUnsubscribe(
    bestMethod: bestMethod,
    httpsUrls: List<Uri>.unmodifiable(httpsUrls),
    mailtoUris: List<Uri>.unmodifiable(mailtoUris),
    hasOneClickPost: hasOneClickPost && httpsUrls.isNotEmpty,
  );
}

UnsubscribeMethod _resolveBestMethod({
  required bool hasHttps,
  required bool hasMailto,
  required bool hasOneClick,
}) {
  if (hasHttps && hasOneClick) {
    return UnsubscribeMethod.oneClick;
  }
  if (hasHttps) {
    return UnsubscribeMethod.https;
  }
  if (hasMailto) {
    return UnsubscribeMethod.mailto;
  }
  return UnsubscribeMethod.none;
}

List<String> _splitHeaderUriTokens(String raw) {
  final tokens = <String>[];
  final current = StringBuffer();
  var inAngles = false;

  for (var i = 0; i < raw.length; i++) {
    final char = raw[i];
    if (char == '<') {
      if (current.isNotEmpty && !inAngles) {
        final stray = current.toString().trim();
        if (stray.isNotEmpty) {
          tokens.add(stray);
        }
        current.clear();
      }
      inAngles = true;
      continue;
    }
    if (char == '>') {
      if (inAngles) {
        tokens.add(current.toString());
        current.clear();
        inAngles = false;
      } else {
        current.clear();
      }
      continue;
    }
    if (char == ',' && !inAngles) {
      tokens.add(current.toString());
      current.clear();
      continue;
    }
    if (char == '\r' || char == '\n') {
      continue;
    }
    current.write(char);
  }

  if (current.isNotEmpty && !inAngles) {
    tokens.add(current.toString());
  }
  return tokens;
}

List<int>? _decodeBase64Safe(String input) {
  if (input.isEmpty) {
    return const <int>[];
  }
  final normalized = input.replaceAll(RegExp(r'\s+'), '');
  final rem = normalized.length % 4;
  final padded = rem == 0
      ? normalized
      : normalized.padRight(normalized.length + (4 - rem), '=');
  try {
    return base64.decode(padded);
  } on FormatException {
    return null;
  }
}

List<int> _decodeQuotedPrintableBytes(String input) {
  final bytes = <int>[];
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (ch == '_') {
      bytes.add(0x20);
    } else if (ch == '=' && i + 2 < input.length) {
      final hex = input.substring(i + 1, i + 3);
      final parsed = int.tryParse(hex, radix: 16);
      if (parsed != null) {
        bytes.add(parsed);
        i += 2;
      } else {
        bytes.addAll(utf8.encode(ch));
      }
    } else {
      bytes.addAll(utf8.encode(ch));
    }
  }
  return bytes;
}

String _decodeBytes(List<int> bytes, String charset) {
  if (charset == 'iso-8859-1' ||
      charset == 'iso8859-1' ||
      charset == 'latin1' ||
      charset == 'windows-1252') {
    return latin1.decode(bytes);
  }
  return utf8.decode(bytes, allowMalformed: true);
}

String _stripQuotes(String value) {
  var result = value.trim();
  if (result.length >= 2 && result.startsWith('"') && result.endsWith('"')) {
    result = result.substring(1, result.length - 1).trim();
  }
  return result.replaceAll(r'\"', '"').replaceAll(r'\\', r'\');
}

/// Consumer mailbox domains, where the full address identifies one person
/// and is therefore kept as is. Regional variants are matched by prefix.
const Set<String> consumerMailDomains = <String>{
  'gmail.com',
  'googlemail.com',
  'yahoo.com',
  'ymail.com',
  'rocketmail.com',
  'outlook.com',
  'hotmail.com',
  'live.com',
  'msn.com',
  'icloud.com',
  'me.com',
  'mac.com',
  'aol.com',
  'proton.me',
  'protonmail.com',
  'pm.me',
  'gmx.com',
  'gmx.net',
  'gmx.de',
  'web.de',
  'mail.com',
  'zoho.com',
  'fastmail.com',
  'hey.com',
  'tutanota.com',
  'yandex.com',
  'yandex.ru',
  'qq.com',
  '163.com',
  '126.com',
  'naver.com',
};

const List<String> _consumerMailPrefixes = <String>[
  'yahoo.',
  'hotmail.',
  'outlook.',
  'live.',
  'gmx.',
  'yandex.',
];

/// Whether [domain] is a consumer mailbox provider (see
/// [consumerMailDomains]).
bool isConsumerMailDomain(String domain) {
  final normalized = domain.trim().toLowerCase();
  if (consumerMailDomains.contains(normalized)) {
    return true;
  }
  return _consumerMailPrefixes.any(normalized.startsWith);
}

final RegExp _longDigitRun = RegExp(r'\d{6,}');
final RegExp _longHexRun = RegExp('[0-9a-f]{12,}', caseSensitive: false);
final RegExp _bounceStylePrefix = RegExp(
  r'^(?:bounces?|return|returns|reply|replies)(?:[-_.=+]|\d)[A-Za-z0-9]',
  caseSensitive: false,
);

/// Whether an address local part looks tokenised (per-recipient): it carries
/// a `+` tag, a long run of digits or hex, or starts with bounce / return /
/// reply followed by a token.
bool looksTokenisedLocalPart(String localPart) {
  if (localPart.contains('+')) {
    return true;
  }
  if (_longDigitRun.hasMatch(localPart)) {
    return true;
  }
  for (final match in _longHexRun.allMatches(localPart)) {
    final run = match.group(0)!;
    // Mixed digits and letters: avoids flagging plain words.
    if (run.contains(RegExp(r'\d')) &&
        run.contains(RegExp('[a-f]', caseSensitive: false))) {
      return true;
    }
  }
  return _bounceStylePrefix.hasMatch(localPart);
}

/// The sender address that may be stored or shown.
///
/// Per-recipient addresses (see [looksTokenisedLocalPart]) at non-consumer
/// domains are reduced to their domain; the display name is kept separately.
/// Addresses at consumer mail domains are kept in full because there the
/// address identifies an individual sender.
String privacySafeSenderAddress(String address) {
  final at = address.lastIndexOf('@');
  if (at <= 0 || at == address.length - 1) {
    return address;
  }
  final domain = address.substring(at + 1).toLowerCase();
  if (isConsumerMailDomain(domain)) {
    return address;
  }
  return looksTokenisedLocalPart(address.substring(0, at)) ? domain : address;
}
