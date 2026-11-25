import 'dart:async';
import 'dart:io';

import 'package:enough_mail/enough_mail.dart';

import '../../core/errors/app_exception.dart';
import '../../core/models/email_message.dart';
import '../../core/models/message_header.dart';
import '../../core/models/provider_capabilities.dart';
import '../../core/models/provider_credentials.dart';
import '../../core/models/sync_state.dart';
import '../../data/local_sync_state_store.dart';
import '../../data/sync_state_repository.dart';
import '../email_provider.dart';
import 'cancellation_token.dart';
import 'html_to_text.dart';
import 'imap_config.dart';
import 'imap_fetch_result.dart';

/// Factory creating an `enough_mail` [ImapClient] for a single IMAP session.
typedef ImapClientFactory = ImapClient Function({
  required Duration commandTimeout,
});

/// Callback receiving non-sensitive protocol audit lines (for example
/// confirming `EXAMINE` rather than `SELECT`). Credentials are never logged.
typedef ProtocolLogCallback = void Function(String line);

/// Strictly read-only, 100% on-device IMAP reader implementing [EmailProvider].
///
/// Guarantees:
/// - Opens mailboxes solely with `EXAMINE`, never `SELECT`.
/// - Fetches headers and explicit body fallbacks solely with `BODY.PEEK`.
/// - Exposes no write, flag-mutation, delete, move, append, or SMTP methods.
/// - Never logs credentials, email addresses, subjects, or bodies.
final class ImapReaderService implements EmailProvider {
  /// Creates an [ImapReaderService].
  factory ImapReaderService({
    ImapConfig? config,
    CredentialStore? credentialStore,
    SyncStateRepository? syncStateRepository,
    SenderAggregateStore? aggregateStore,
    Duration connectTimeout = const Duration(seconds: 15),
    Duration commandTimeout = const Duration(seconds: 30),
    int batchSize = 200,
    int defaultSinceDays = 30,
    int maxBodyBytes = 256 * 1024,
    int maxRetries = 2,
    Duration initialBackoff = const Duration(milliseconds: 250),
    ImapClientFactory? clientFactory,
    ProtocolLogCallback? protocolLogger,
    DateTime Function()? now,
  }) {
    return ImapReaderService._(
      config,
      credentialStore,
      syncStateRepository,
      aggregateStore,
      connectTimeout,
      commandTimeout,
      batchSize,
      defaultSinceDays,
      maxBodyBytes,
      maxRetries,
      initialBackoff,
      clientFactory ?? _defaultClientFactory,
      protocolLogger,
      now ?? DateTime.now,
    );
  }

  ImapReaderService._(
    this._activeConfig,
    this._credentialStore,
    this._syncStateRepository,
    this._aggregateStore,
    this.connectTimeout,
    this.commandTimeout,
    this.batchSize,
    this.defaultSinceDays,
    this.maxBodyBytes,
    this.maxRetries,
    this.initialBackoff,
    this._clientFactory,
    this.protocolLogger,
    this._now,
  );

  static const ServerRejected _readWriteRejected = ServerRejected(
    serverMessage: 'Mailbox opened read-write instead of read-only.',
  );

  static const String _h1 = '(UID FLAGS BODY.PEEK[HEADER.FIELDS (';
  static const String _h2 = 'FROM SUBJECT DATE LIST-UNSUBSCRIBE ';
  static const String _h3 = 'LIST-UNSUBSCRIBE-POST LIST-ID PRECEDENCE)])';
  static const String _headerFetchCriteria = '$_h1$_h2$_h3';
  static const String _unsubscribeHeaderCriteria =
      '(UID BODY.PEEK[HEADER.FIELDS (FROM DATE LIST-ID LIST-UNSUBSCRIBE '
      'LIST-UNSUBSCRIBE-POST)])';

  /// Characters allowed in a sender search value (List-Id, domain or
  /// address). Anything else is rejected rather than escaped, so no value can
  /// change the IMAP command.
  static final RegExp _safeSearchValue = RegExp(r'^[A-Za-z0-9._@+\-]{1,200}$');

  static const List<String> _imapMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Connection establishment timeout.
  final Duration connectTimeout;

  /// Per-command socket read/write timeout.
  final Duration commandTimeout;

  /// Maximum UIDs requested per `UID FETCH` batch (200 by default).
  final int batchSize;

  /// Default lookback window in days when `lastSyncedUid == 0`.
  final int defaultSinceDays;

  /// Byte cap applied to explicit `fetchMessageBody` requests (256 KB).
  final int maxBodyBytes;

  /// Maximum retries for transient [NetworkError] or [TimeoutError] failures.
  final int maxRetries;

  /// Initial delay before exponential backoff retries.
  final Duration initialBackoff;

  /// Optional non-sensitive protocol logger (never receives credentials).
  final ProtocolLogCallback? protocolLogger;

  final CredentialStore? _credentialStore;
  final SyncStateRepository? _syncStateRepository;
  final SenderAggregateStore? _aggregateStore;
  final ImapClientFactory _clientFactory;
  final DateTime Function() _now;

  ImapConfig? _activeConfig;
  Future<void> _serialQueue = Future<void>.value();

  static ImapClient _defaultClientFactory({required Duration commandTimeout}) {
    return ImapClient(
      defaultWriteTimeout: commandTimeout,
      defaultResponseTimeout: commandTimeout,
    );
  }

  @override
  String get id => _activeConfig?.providerId ?? 'imap';

  @override
  String get displayName {
    switch (id) {
      case 'gmail_imap':
        return 'Gmail';
      case 'yahoo_imap':
        return 'Yahoo Mail';
      case 'icloud_imap':
        return 'iCloud Mail';
      default:
        return 'IMAP';
    }
  }

  @override
  ProviderCapabilities get capabilities {
    return ProviderCapabilities(
      supportsReadOnlyExamine: true,
      supportsUidValidity: true,
      supportsBodyPeekFallback: true,
      requiresAppPassword: true,
      defaultHost: _activeConfig?.host,
      defaultPort: _activeConfig?.port ?? 993,
      usesTls: _activeConfig?.useSsl ?? true,
    );
  }

  @override
  Future<void> connect(ProviderCredentials credentials) async {
    final host = credentials.host ?? _activeConfig?.host;
    if (host == null || host.isEmpty) {
      throw const ProviderConnectionException(
        'IMAP host is required before connecting.',
      );
    }
    final nextConfig = ImapConfig(
      host: host,
      port: credentials.port,
      useSsl: _activeConfig?.useSsl ?? true,
      email: credentials.email,
      appPassword: credentials.secret,
      providerId: _activeConfig?.providerId ?? _inferProviderId(host),
    );
    await testConnection(configOverride: nextConfig);
    _activeConfig = nextConfig;
    await _credentialStore?.write(nextConfig.providerId, credentials);
  }

  @override
  Future<void> disconnect() async {
    _activeConfig = null;
  }

  @override
  Future<HeaderSyncResult> listMessageHeaders({
    String folder = 'INBOX',
    int? sinceUid,
    DateTime? sinceDate,
    int? limit,
    void Function(HeaderSyncProgress progress)? onProgress,
  }) async {
    final config = _requireConfig();
    final stored = await _syncStateRepository?.load(config.providerId, folder);
    final fallbackState = SyncState(
      providerId: config.providerId,
      folder: folder,
      uidValidity: 0,
      lastSyncedUid: sinceUid ?? 0,
      lastSyncedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
    final initialState = stored ?? fallbackState;
    var sinceDays = defaultSinceDays;
    if (sinceDate != null) {
      final delta = _now().toUtc().difference(sinceDate.toUtc());
      sinceDays = delta.inDays.clamp(1, 3650);
    }

    final result = await fetchNewHeaders(
      initialState,
      sinceDays: sinceDays,
      onProgress: onProgress,
    );
    await _syncStateRepository?.save(result.syncState);

    final limited = result.messages.take(limit ?? result.messages.length);
    final mapped = limited.map((m) => m.toMessageHeader(folder: folder));
    final headers = mapped.toList(growable: false);

    return HeaderSyncResult(
      headers: headers,
      uidValidity: result.syncState.uidValidity,
      lastUid: result.syncState.lastSyncedUid,
      hasMore: limit != null && result.messages.length > limit,
    );
  }

  /// Verifies connectivity, login, and read-only `EXAMINE INBOX` access.
  ///
  /// For iCloud (`imap.mail.me.com`), attempts the local username without
  /// domain first and falls back to the full email address on auth failure.
  Future<void> testConnection({ImapConfig? configOverride}) {
    final config = configOverride ?? _requireConfig();
    return _runExclusive(() {
      return _withSession(
        config,
        (client) async {
          final box = await _examineFolder(client, 'INBOX');
          if (box.isReadWrite) {
            throw _readWriteRejected;
          }
        },
      );
    });
  }

  /// Fetches headers newer than [state] using read-only `EXAMINE` and
  /// `BODY.PEEK`.
  ///
  /// - Discards [state.lastSyncedUid] and performs a full resync when
  ///   `UIDVALIDITY` changes.
  /// - Filters out UIDs `<= lastSyncedUid` to handle the IMAP `n:*` quirk.
  /// - Returns the new [SyncState] only after all batches succeed.
  Future<ImapFetchResult> fetchNewHeaders(
    SyncState state, {
    ImapConfig? configOverride,
    CancellationToken? cancellationToken,
    int? sinceDays,
    void Function(HeaderSyncProgress progress)? onProgress,
  }) {
    final config = configOverride ?? _requireConfig();
    return _runExclusive(() {
      return _withBackoff(
        cancellationToken: cancellationToken,
        operation: () {
          return _withSession(
            config,
            (client) async {
              cancellationToken?.throwIfCancelled();
              final examined = await _examineFolder(client, state.folder);
              if (examined.isReadWrite) {
                throw _readWriteRejected;
              }

              final remoteUidValidity = examined.uidValidity ?? 0;
              final hasOldUid = state.uidValidity != 0;
              final hasNewUid = remoteUidValidity != 0;
              final uidChanged = remoteUidValidity != state.uidValidity;
              final uidValidityChanged = hasOldUid && hasNewUid && uidChanged;
              var effectiveLastUid = state.lastSyncedUid;
              if (uidValidityChanged) {
                effectiveLastUid = 0;
              }

              var searchCriteria = 'UID ${effectiveLastUid + 1}:*';
              if (effectiveLastUid == 0) {
                final dateStr = _formatImapDate(sinceDays ?? defaultSinceDays);
                searchCriteria = 'SINCE $dateStr';
              }

              _logProtocol('C: UID SEARCH $searchCriteria');
              final searchResult = await _runCommand(
                () => client.uidSearchMessages(
                  searchCriteria: searchCriteria,
                  responseTimeout: commandTimeout,
                ),
              );

              final sequence = searchResult.matchingSequence;
              var matchedUids = <int>[];
              if (sequence != null && sequence.isNotEmpty) {
                matchedUids = sequence.toList();
              }
              final pendingSet = <int>{};
              for (final uid in matchedUids) {
                if (uid > effectiveLastUid) {
                  pendingSet.add(uid);
                }
              }
              final pendingUids = pendingSet.toList();
              pendingUids.sort();

              final messages = <EmailMessage>[];
              var offset = 0;
              while (offset < pendingUids.length) {
                cancellationToken?.throwIfCancelled();
                final end = (offset + batchSize).clamp(0, pendingUids.length);
                final batch = pendingUids.sublist(offset, end);
                final fetchSeq = MessageSequence.fromIds(batch, isUid: true);

                final range = '${batch.first}:${batch.last}';
                _logProtocol('C: UID FETCH $range $_headerFetchCriteria');
                final fetchResult = await _runCommand(
                  () => client.uidFetchMessages(
                    fetchSeq,
                    _headerFetchCriteria,
                    responseTimeout: commandTimeout,
                  ),
                );
                for (final mime in fetchResult.messages) {
                  final parsed = _toEmailMessage(mime);
                  if (parsed != null && parsed.uid > effectiveLastUid) {
                    messages.add(parsed);
                  }
                }
                onProgress?.call(
                  HeaderSyncProgress(
                    folder: state.folder,
                    fetchedCount: messages.length,
                    totalEstimated: pendingUids.length,
                  ),
                );
                offset += batchSize;
              }

              cancellationToken?.throwIfCancelled();
              messages.sort((a, b) => a.uid.compareTo(b.uid));

              var highestUid = effectiveLastUid;
              for (final uid in pendingUids) {
                if (uid > highestUid) {
                  highestUid = uid;
                }
              }

              var nextUidValidity = state.uidValidity;
              if (remoteUidValidity != 0) {
                nextUidValidity = remoteUidValidity;
              }
              final nextState = state.copyWith(
                uidValidity: nextUidValidity,
                lastSyncedUid: highestUid,
                lastSyncedAt: _now().toUtc(),
              );
              return ImapFetchResult(
                messages: List<EmailMessage>.unmodifiable(messages),
                syncState: nextState,
              );
            },
          );
        },
      );
    });
  }

  /// Explicitly fetches a single message body in read-only mode (`BODY.PEEK`).
  ///
  /// Caps transfer size at [maxBodyBytes], prefers `text/plain`, and converts
  /// `text/html` to plain text when no plain-text part exists. Never sets
  /// `\Seen`.
  Future<String?> fetchMessageBody(
    int uid, {
    String folder = 'INBOX',
    ImapConfig? configOverride,
  }) {
    final config = configOverride ?? _requireConfig();
    return _runExclusive(() {
      return _withBackoff(
        operation: () {
          return _withSession(
            config,
            (client) async {
              final examined = await _examineFolder(client, folder);
              if (examined.isReadWrite) {
                throw _readWriteRejected;
              }
              const c1 = '(UID FLAGS BODY.PEEK[HEADER.FIELDS (';
              const c2 = 'CONTENT-TYPE CONTENT-TRANSFER-ENCODING ';
              const c3 = 'MIME-VERSION)] ';
              final c4 = 'BODY.PEEK[TEXT]<0.$maxBodyBytes>)';
              final criteria = '$c1$c2$c3$c4';
              _logProtocol('C: UID FETCH $uid $criteria');
              final result = await _runCommand(
                () => client.uidFetchMessage(
                  uid,
                  criteria,
                  responseTimeout: commandTimeout,
                ),
              );
              if (result.messages.isEmpty) {
                return null;
              }
              return _extractPlainTextBody(result.messages.first);
            },
          );
        },
      );
    });
  }

  /// Fetches the unsubscribe headers (From, Date, List-Id, List-Unsubscribe,
  /// List-Unsubscribe-Post) of the newest message from one sender, read-only
  /// (`EXAMINE`, `UID SEARCH`, `BODY.PEEK`; no subject, no body).
  ///
  /// Matches by [listId] when given (`HEADER List-Id`), otherwise by [from]
  /// (`FROM`, a domain or address). Returns `null` when nothing matches.
  /// Throws [ArgumentError] for values outside the safe character set.
  /// The result is meant to be used immediately and never stored.
  Future<MessageHeader?> fetchLatestUnsubscribeHeaders({
    String? listId,
    String? from,
    String folder = 'INBOX',
    ImapConfig? configOverride,
    CancellationToken? cancellationToken,
  }) {
    final String criteria;
    if (listId != null && listId.isNotEmpty) {
      if (!_safeSearchValue.hasMatch(listId)) {
        throw ArgumentError('Unsupported List-Id value.');
      }
      criteria = 'HEADER List-Id "$listId"';
    } else if (from != null && from.isNotEmpty) {
      if (!_safeSearchValue.hasMatch(from)) {
        throw ArgumentError('Unsupported sender value.');
      }
      criteria = 'FROM "$from"';
    } else {
      throw ArgumentError('A List-Id or sender is required.');
    }

    final config = configOverride ?? _requireConfig();
    return _runExclusive(() {
      return _withBackoff(
        cancellationToken: cancellationToken,
        operation: () {
          return _withSession(
            config,
            (client) async {
              cancellationToken?.throwIfCancelled();
              final examined = await _examineFolder(client, folder);
              if (examined.isReadWrite) {
                throw _readWriteRejected;
              }
              _logProtocol('C: UID SEARCH <sender criteria>');
              final searchResult = await _runCommand(
                () => client.uidSearchMessages(
                  searchCriteria: criteria,
                  responseTimeout: commandTimeout,
                ),
              );
              final uids = searchResult.matchingSequence?.toList() ?? <int>[];
              if (uids.isEmpty) {
                return null;
              }
              final newest = uids.reduce((a, b) => a > b ? a : b);
              cancellationToken?.throwIfCancelled();
              _logProtocol('C: UID FETCH $newest $_unsubscribeHeaderCriteria');
              final fetched = await _runCommand(
                () => client.uidFetchMessage(
                  newest,
                  _unsubscribeHeaderCriteria,
                  responseTimeout: commandTimeout,
                ),
              );
              if (fetched.messages.isEmpty) {
                return null;
              }
              return _toEmailMessage(fetched.messages.first)
                  ?.toMessageHeader(folder: folder);
            },
          );
        },
      );
    });
  }

  /// Removes stored credentials, sync state, and sender aggregates on-device.
  Future<void> wipeAll() async {
    _activeConfig = null;
    await _credentialStore?.clearAll();
    await _syncStateRepository?.clearAll();
    await _aggregateStore?.clearAll();
  }

  ImapConfig _requireConfig() {
    final config = _activeConfig;
    if (config == null) {
      throw const ProviderConnectionException(
        'IMAP service is not configured. Call connect() or pass config.',
      );
    }
    return config;
  }

  Future<T> _runExclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final previous = _serialQueue.catchError((Object _) {});
    _serialQueue = previous.then((_) async {
      try {
        completer.complete(await action());
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<T> _withBackoff<T>({
    required Future<T> Function() operation,
    CancellationToken? cancellationToken,
  }) async {
    var attempt = 0;
    var delay = initialBackoff;
    while (true) {
      cancellationToken?.throwIfCancelled();
      try {
        return await operation();
      } on NetworkError {
        if (attempt >= maxRetries) {
          rethrow;
        }
      } on TimeoutError {
        if (attempt >= maxRetries) {
          rethrow;
        }
      }
      attempt++;
      cancellationToken?.throwIfCancelled();
      await Future<void>.delayed(delay);
      delay *= 2;
    }
  }

  Future<T> _withSession<T>(
    ImapConfig config,
    Future<T> Function(ImapClient client) action,
  ) async {
    final candidates = config.loginCandidates;
    for (var i = 0; i < candidates.length; i++) {
      final username = candidates[i];
      final hasNext = i < candidates.length - 1;
      final client = _clientFactory(commandTimeout: commandTimeout);
      try {
        _logProtocol(
          'C: CONNECT ${config.host}:${config.port} (ssl=${config.useSsl})',
        );
        await _connectClient(client, config);
        _logProtocol('C: LOGIN <redacted>');
        await _loginClient(client, username, config.appPassword);
        return await action(client);
      } on AuthFailed {
        if (hasNext) {
          continue;
        }
        rethrow;
      } finally {
        await _safeClose(client);
      }
    }
    throw const AuthFailed(serverMessage: 'No login candidates succeeded.');
  }

  Future<void> _connectClient(ImapClient client, ImapConfig config) async {
    try {
      final connectFuture = client.connectToServer(
        config.host,
        config.port,
        isSecure: config.useSsl,
        timeout: connectTimeout,
      );
      await connectFuture.timeout(connectTimeout);
    } on TimeoutException {
      throw TimeoutError(
        'Timed out connecting to ${config.host}:${config.port}.',
        duration: connectTimeout,
      );
    } on TlsException catch (error) {
      throw TlsError(
        'TLS handshake failed for ${config.host}:${config.port}.',
        cause: error,
      );
    } on SocketException catch (error) {
      throw NetworkError(
        'Network error connecting to ${config.host}:${config.port}.',
        cause: error,
      );
    } on ImapException catch (error) {
      throw ServerRejected(
        serverMessage: error.message ?? 'Connection rejected.',
      );
    } on Object catch (error) {
      throw NetworkError(
        'Unexpected connection error for ${config.host}:${config.port}.',
        cause: error,
      );
    }
  }

  Future<void> _loginClient(
    ImapClient client,
    String username,
    String appPassword,
  ) async {
    try {
      await client.login(username, appPassword).timeout(commandTimeout);
    } on TimeoutException {
      throw TimeoutError('IMAP LOGIN timed out.', duration: commandTimeout);
    } on TlsException catch (error) {
      throw TlsError('TLS error during IMAP LOGIN.', cause: error);
    } on SocketException catch (error) {
      throw NetworkError('Network error during IMAP LOGIN.', cause: error);
    } on ImapException catch (error) {
      final serverMsg = error.message ?? 'LOGIN rejected.';
      if (_looksLikeAuthFailure(serverMsg)) {
        throw AuthFailed(serverMessage: serverMsg);
      }
      throw ServerRejected(serverMessage: serverMsg);
    } on Object catch (error) {
      throw NetworkError('Connection lost during IMAP LOGIN.', cause: error);
    }
  }

  Future<Mailbox> _examineFolder(ImapClient client, String folder) async {
    final box = Mailbox(
      encodedName: folder,
      encodedPath: folder,
      flags: <MailboxFlag>[],
      pathSeparator: '/',
    );
    _logProtocol('C: EXAMINE $folder');
    final examined = await _runCommand(() => client.examineMailbox(box));
    final uidVal = examined.uidValidity ?? 0;
    final ro = !examined.isReadWrite;
    _logProtocol('S: OK EXAMINE $folder uidValidity=$uidVal readOnly=$ro');
    return examined;
  }

  Future<T> _runCommand<T>(Future<T> Function() command) async {
    try {
      return await command().timeout(commandTimeout);
    } on TimeoutException {
      throw TimeoutError('IMAP command timed out.', duration: commandTimeout);
    } on TlsException catch (error) {
      throw TlsError('TLS error during IMAP command.', cause: error);
    } on SocketException catch (error) {
      throw NetworkError('Network error during IMAP command.', cause: error);
    } on ImapException catch (error) {
      throw ServerRejected(
        serverMessage: error.message ?? 'IMAP command rejected.',
      );
    } on Object catch (error) {
      throw NetworkError(
        'Connection dropped during IMAP command.',
        cause: error,
      );
    }
  }

  Future<void> _safeClose(ImapClient client) async {
    try {
      if (client.isLoggedIn) {
        _logProtocol('C: LOGOUT');
        await client.logout().timeout(const Duration(seconds: 3));
      }
    } on Object catch (_) {
      // Best-effort LOGOUT before tearing down socket.
    } finally {
      try {
        await client.disconnect();
      } on Object catch (_) {
        // Socket already closed.
      }
    }
  }

  String _formatImapDate(int daysAgo) {
    final cutoff = _now().toUtc().subtract(Duration(days: daysAgo));
    final day = cutoff.day.toString().padLeft(2, '0');
    final month = _imapMonths[cutoff.month - 1];
    final year = cutoff.year;
    return '$day-$month-$year';
  }

  EmailMessage? _toEmailMessage(MimeMessage mime) {
    final uid = mime.uid;
    if (uid == null) {
      return null;
    }

    final headerMap = <String, String>{};
    for (final header in mime.headers ?? const <Header>[]) {
      final key = header.name.toLowerCase();
      final unfolded = _unfoldHeader(header.value ?? '');
      final decoded = MailCodec.decodeHeader(unfolded) ?? unfolded;
      headerMap[key] = decoded.trim();
    }

    final fromAddresses = mime.from;
    var fromEmail = '';
    String? displayName;
    if (fromAddresses != null && fromAddresses.isNotEmpty) {
      fromEmail = fromAddresses.first.email.trim();
      final name = fromAddresses.first.personalName?.trim();
      displayName = (name == null || name.isEmpty) ? null : name;
    } else {
      fromEmail = _fallbackAddress(headerMap['from'] ?? '');
    }

    final decodedSubject = mime.decodeSubject()?.trim();
    var subject = headerMap['subject'] ?? '';
    if (decodedSubject != null && decodedSubject.isNotEmpty) {
      subject = decodedSubject;
    }

    final fallbackDate = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final date = mime.decodeDate()?.toUtc() ?? fallbackDate;

    return EmailMessage(
      uid: uid,
      from: fromEmail,
      fromDisplayName: displayName,
      subject: subject,
      date: date,
      headers: headerMap,
    );
  }

  String? _extractPlainTextBody(MimeMessage mime) {
    final plain = mime.decodeTextPlainPart();
    if (plain != null && plain.trim().isNotEmpty) {
      return _capText(plain);
    }

    final html = mime.decodeTextHtmlPart();
    if (html != null && html.trim().isNotEmpty) {
      final converted = htmlToPlainText(html);
      return converted.isEmpty ? null : _capText(converted);
    }

    final raw = mime.decodeContentText();
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final htmlTagPattern = RegExp(
      r'<(html|body|div|p|br|table|a)\b',
      caseSensitive: false,
    );
    final looksLikeHtml = htmlTagPattern.hasMatch(raw);
    final result = looksLikeHtml ? htmlToPlainText(raw) : raw.trim();
    return result.isEmpty ? null : _capText(result);
  }

  String _capText(String text) {
    if (text.length <= maxBodyBytes) {
      return text;
    }
    return text.substring(0, maxBodyBytes);
  }

  static String _unfoldHeader(String value) {
    return value.replaceAll(RegExp(r'\r?\n[ \t]+'), ' ');
  }

  static String _fallbackAddress(String raw) {
    final match = RegExp(r'<([^<>@\s]+@[^<>@\s]+)>').firstMatch(raw);
    if (match != null) {
      return match.group(1)!.trim();
    }
    return raw.trim();
  }

  static bool _looksLikeAuthFailure(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('[authenticationfailed]')) {
      return true;
    }
    if (lower.contains('authentication failed')) {
      return true;
    }
    if (lower.contains('invalid credentials')) {
      return true;
    }
    if (lower.contains('bad username or password')) {
      return true;
    }
    return lower.startsWith('no ');
  }

  static String _inferProviderId(String host) {
    final lower = host.toLowerCase();
    if (lower.contains('gmail')) {
      return 'gmail_imap';
    }
    if (lower.contains('yahoo')) {
      return 'yahoo_imap';
    }
    if (lower.contains('mail.me.com') || lower.contains('icloud')) {
      return 'icloud_imap';
    }
    return 'custom_imap';
  }

  void _logProtocol(String line) {
    protocolLogger?.call(line);
  }
}
