import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../analysis/header_parsing.dart';
import '../analysis/sender_category.dart';
import '../core/models/sync_state.dart';
import '../core/models/unsubscribe_method.dart';
import '../core/models/unsubscribe_record.dart';
import 'sync_state_repository.dart';

/// Persisted per-sender metadata aggregate (never stores subjects or bodies).
@immutable
final class SenderAggregate {
  /// Creates an immutable [SenderAggregate].
  const SenderAggregate({
    required this.senderAddress,
    required this.messageCount,
    required this.lastReceivedAt,
    required this.hasListUnsubscribe,
    required this.hasOneClickUnsubscribe,
    this.displayName,
    this.senderKey,
    this.senderDomain,
    this.listId,
    this.firstReceivedAt,
    this.emailsPerMonth = 0.0,
    this.unsubscribeMethod = UnsubscribeMethod.none,
    this.unsubscribeHost,
    this.category = SenderCategory.other,
    this.categoryConfidence = 0.0,
    this.userCategoryOverride,
    this.unsubscribe = UnsubscribeRecord.none,
    this.deletionGuideOpenedAt,
  });

  /// Deserializes a [SenderAggregate] from JSON.
  factory SenderAggregate.fromJson(Map<String, dynamic> json) {
    final rawFirst = json['firstReceivedAt'] as String?;
    final rawMethod = json['unsubscribeMethod'] as String?;
    final rawCategory = json['category'] as String?;
    final rawOverride = json['userCategoryOverride'] as String?;

    return SenderAggregate(
      senderAddress: privacySafeSenderAddress(json['senderAddress'] as String),
      displayName: json['displayName'] as String?,
      messageCount: json['messageCount'] as int,
      lastReceivedAt: DateTime.parse(json['lastReceivedAt'] as String),
      hasListUnsubscribe: json['hasListUnsubscribe'] as bool? ?? false,
      hasOneClickUnsubscribe: json['hasOneClickUnsubscribe'] as bool? ?? false,
      senderKey: json['senderKey'] as String?,
      senderDomain: json['senderDomain'] as String?,
      listId: json['listId'] as String?,
      firstReceivedAt: rawFirst == null ? null : DateTime.parse(rawFirst),
      emailsPerMonth: (json['emailsPerMonth'] as num?)?.toDouble() ?? 0.0,
      unsubscribeMethod: _parseUnsubscribeMethod(rawMethod),
      unsubscribeHost: json['unsubscribeHost'] as String? ??
          _legacyUnsubscribeHost(json, _parseUnsubscribeMethod(rawMethod)),
      category: _parseCategory(rawCategory) ?? SenderCategory.other,
      categoryConfidence:
          (json['categoryConfidence'] as num?)?.toDouble() ?? 0.0,
      userCategoryOverride: _parseCategory(rawOverride),
      unsubscribe: UnsubscribeRecord.fromJson(json['unsubscribe']),
      deletionGuideOpenedAt: json['deletionGuideOpenedAt'] is String
          ? DateTime.tryParse(json['deletionGuideOpenedAt'] as String)
          : null,
    );
  }

  /// Normalized primary sender email address.
  final String senderAddress;

  /// Optional display name for UI grouping.
  final String? displayName;

  /// Canonical grouping key (`list:<listId>` or `domain:<senderDomain>`).
  final String? senderKey;

  /// Normalized sender email domain (for example `example.com`).
  final String? senderDomain;

  /// Normalized `List-Id` identifier when messages carry a mailing-list ID.
  final String? listId;

  /// Total messages observed from this sender across synced batches.
  final int messageCount;

  /// Earliest message timestamp observed for this sender group.
  final DateTime? firstReceivedAt;

  /// Most recent message timestamp from this sender.
  final DateTime lastReceivedAt;

  /// Estimated monthly email frequency for this sender group.
  final double emailsPerMonth;

  /// Whether at least one message exposed a `List-Unsubscribe` header.
  final bool hasListUnsubscribe;

  /// Whether at least one message supported RFC 8058 one-click unsubscribe.
  final bool hasOneClickUnsubscribe;

  /// Preferred unsubscribe mechanism (`oneClick`, `https`, `mailto`, `none`).
  final UnsubscribeMethod unsubscribeMethod;

  /// Host of the preferred unsubscribe target (`https` host or mail domain).
  ///
  /// Full unsubscribe URLs and addresses are never persisted: they often
  /// carry per-user tokens or the user's address. Unsubscribing fetches fresh
  /// headers and keeps the full target in memory only for that action.
  final String? unsubscribeHost;

  /// Deterministic on-device category assigned by header heuristics.
  final SenderCategory category;

  /// Heuristic confidence score in `[0.0, 1.0]`.
  final double categoryConfidence;

  /// Optional user-selected local category override.
  final SenderCategory? userCategoryOverride;

  /// Unsubscribe status, method, reason and request time (no URLs).
  final UnsubscribeRecord unsubscribe;

  /// When the user last opened the Delete-account panel for this sender.
  final DateTime? deletionGuideOpenedAt;

  /// Effective category respecting any local [userCategoryOverride].
  SenderCategory get effectiveCategory => userCategoryOverride ?? category;

  /// Returns a copy with updated fields.
  SenderAggregate copyWith({
    String? senderAddress,
    String? displayName,
    String? senderKey,
    String? senderDomain,
    String? listId,
    int? messageCount,
    DateTime? firstReceivedAt,
    DateTime? lastReceivedAt,
    double? emailsPerMonth,
    bool? hasListUnsubscribe,
    bool? hasOneClickUnsubscribe,
    UnsubscribeMethod? unsubscribeMethod,
    String? unsubscribeHost,
    SenderCategory? category,
    double? categoryConfidence,
    SenderCategory? userCategoryOverride,
    bool clearUserCategoryOverride = false,
    UnsubscribeRecord? unsubscribe,
    DateTime? deletionGuideOpenedAt,
  }) {
    return SenderAggregate(
      senderAddress: senderAddress ?? this.senderAddress,
      displayName: displayName ?? this.displayName,
      senderKey: senderKey ?? this.senderKey,
      senderDomain: senderDomain ?? this.senderDomain,
      listId: listId ?? this.listId,
      messageCount: messageCount ?? this.messageCount,
      firstReceivedAt: firstReceivedAt ?? this.firstReceivedAt,
      lastReceivedAt: lastReceivedAt ?? this.lastReceivedAt,
      emailsPerMonth: emailsPerMonth ?? this.emailsPerMonth,
      hasListUnsubscribe: hasListUnsubscribe ?? this.hasListUnsubscribe,
      hasOneClickUnsubscribe:
          hasOneClickUnsubscribe ?? this.hasOneClickUnsubscribe,
      unsubscribeMethod: unsubscribeMethod ?? this.unsubscribeMethod,
      unsubscribeHost: unsubscribeHost ?? this.unsubscribeHost,
      category: category ?? this.category,
      categoryConfidence: categoryConfidence ?? this.categoryConfidence,
      userCategoryOverride: clearUserCategoryOverride
          ? null
          : (userCategoryOverride ?? this.userCategoryOverride),
      unsubscribe: unsubscribe ?? this.unsubscribe,
      deletionGuideOpenedAt:
          deletionGuideOpenedAt ?? this.deletionGuideOpenedAt,
    );
  }

  /// Serializes this aggregate without subjects or message bodies.
  Map<String, Object?> toJson() => <String, Object?>{
        'senderAddress': senderAddress,
        if (displayName != null) 'displayName': displayName,
        if (senderKey != null) 'senderKey': senderKey,
        if (senderDomain != null) 'senderDomain': senderDomain,
        if (listId != null) 'listId': listId,
        'messageCount': messageCount,
        if (firstReceivedAt != null)
          'firstReceivedAt': firstReceivedAt!.toUtc().toIso8601String(),
        'lastReceivedAt': lastReceivedAt.toUtc().toIso8601String(),
        'emailsPerMonth': emailsPerMonth,
        'hasListUnsubscribe': hasListUnsubscribe,
        'hasOneClickUnsubscribe': hasOneClickUnsubscribe,
        'unsubscribeMethod': unsubscribeMethod.name,
        if (unsubscribeHost != null) 'unsubscribeHost': unsubscribeHost,
        'category': category.name,
        'categoryConfidence': categoryConfidence,
        if (userCategoryOverride != null)
          'userCategoryOverride': userCategoryOverride!.name,
        if (unsubscribe.status != UnsubscribeStatus.none)
          'unsubscribe': unsubscribe.toJson(),
        if (deletionGuideOpenedAt != null)
          'deletionGuideOpenedAt':
              deletionGuideOpenedAt!.toUtc().toIso8601String(),
      };

  /// JSON keys of full unsubscribe targets written by builds before
  /// 2026-11-25. Read once to derive the host, never written again.
  static const List<String> legacyTargetKeys = <String>[
    'unsubscribeUrl',
    'unsubscribeMailto',
  ];

  static String? _legacyUnsubscribeHost(
    Map<String, dynamic> json,
    UnsubscribeMethod method,
  ) {
    final rawUrl = json['unsubscribeUrl'];
    final rawMailto = json['unsubscribeMailto'];
    final url = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    final mailto = rawMailto is String ? Uri.tryParse(rawMailto) : null;
    return ParsedUnsubscribe(
      bestMethod: method,
      httpsUrls: url == null ? const <Uri>[] : <Uri>[url],
      mailtoUris: mailto == null ? const <Uri>[] : <Uri>[mailto],
    ).targetHost;
  }

  static UnsubscribeMethod _parseUnsubscribeMethod(String? raw) {
    for (final method in UnsubscribeMethod.values) {
      if (method.name == raw) {
        return method;
      }
    }
    return UnsubscribeMethod.none;
  }

  static SenderCategory? _parseCategory(String? raw) {
    if (raw == null) {
      return null;
    }
    for (final value in SenderCategory.values) {
      if (value.name == raw) {
        return value;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SenderAggregate &&
        other.senderAddress == senderAddress &&
        other.displayName == displayName &&
        other.senderKey == senderKey &&
        other.senderDomain == senderDomain &&
        other.listId == listId &&
        other.messageCount == messageCount &&
        other.firstReceivedAt == firstReceivedAt &&
        other.lastReceivedAt == lastReceivedAt &&
        other.emailsPerMonth == emailsPerMonth &&
        other.hasListUnsubscribe == hasListUnsubscribe &&
        other.hasOneClickUnsubscribe == hasOneClickUnsubscribe &&
        other.unsubscribeMethod == unsubscribeMethod &&
        other.unsubscribeHost == unsubscribeHost &&
        other.category == category &&
        other.categoryConfidence == categoryConfidence &&
        other.userCategoryOverride == userCategoryOverride &&
        other.unsubscribe == unsubscribe &&
        other.deletionGuideOpenedAt == deletionGuideOpenedAt;
  }

  @override
  int get hashCode => Object.hash(
        senderAddress,
        displayName,
        senderKey,
        senderDomain,
        listId,
        messageCount,
        firstReceivedAt,
        lastReceivedAt,
        emailsPerMonth,
        hasListUnsubscribe,
        hasOneClickUnsubscribe,
        unsubscribeMethod,
        unsubscribeHost,
        category,
        categoryConfidence,
        userCategoryOverride,
        unsubscribe,
        deletionGuideOpenedAt,
      );
}

/// Persistence contract for per-sender aggregates (never subjects or bodies).
abstract interface class SenderAggregateStore {
  /// Loads all saved [SenderAggregate] entries.
  Future<List<SenderAggregate>> loadAll();

  /// Replaces saved [SenderAggregate] entries with [aggregates].
  Future<void> saveAll(List<SenderAggregate> aggregates);

  /// Wipes all persisted sender aggregates.
  Future<void> clearAll();
}

/// File-backed local store persisting only [SyncState] and [SenderAggregate]s.
final class FileLocalDataStore
    implements SyncStateRepository, SenderAggregateStore {
  /// Creates a [FileLocalDataStore] storing data inside [directory].
  FileLocalDataStore(
    this.directory, {
    this.fileName = 'inbox_reset_state.json',
  });

  /// App-private directory where local metadata is written.
  final Directory directory;

  /// File name inside [directory].
  final String fileName;

  File get _file => File('${directory.path}/$fileName');

  String _syncKey(String providerId, String folder) => '$providerId::$folder';

  Future<Map<String, dynamic>> _readRoot() async {
    final file = _file;
    if (!await file.exists()) {
      return <String, dynamic>{};
    }
    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      return <String, dynamic>{};
    }
    final decoded = jsonDecode(content);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return <String, dynamic>{};
  }

  Future<void> _writeRoot(Map<String, dynamic> root) async {
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    await _file.writeAsString(jsonEncode(root), flush: true);
  }

  @override
  Future<SyncState?> load(String providerId, String folder) async {
    final root = await _readRoot();
    final syncStates = root['syncStates'];
    if (syncStates is! Map<String, dynamic>) {
      return null;
    }
    final entry = syncStates[_syncKey(providerId, folder)];
    if (entry is! Map<String, dynamic>) {
      return null;
    }
    return SyncState(
      providerId: entry['providerId'] as String,
      accountId: entry['accountId'] as String? ?? '',
      folder: entry['folder'] as String,
      uidValidity: entry['uidValidity'] as int,
      lastSyncedUid: entry['lastSyncedUid'] as int,
      lastSyncedAt: DateTime.parse(entry['lastSyncedAt'] as String),
    );
  }

  @override
  Future<void> save(SyncState state) async {
    final root = await _readRoot();
    final existing = root['syncStates'];
    final syncStates = existing is Map<String, dynamic>
        ? Map<String, dynamic>.from(existing)
        : <String, dynamic>{};

    syncStates[_syncKey(state.providerId, state.folder)] = <String, Object?>{
      'providerId': state.providerId,
      'accountId': state.accountId,
      'folder': state.folder,
      'uidValidity': state.uidValidity,
      'lastSyncedUid': state.lastSyncedUid,
      'lastSyncedAt': state.lastSyncedAt.toUtc().toIso8601String(),
    };
    root['syncStates'] = syncStates;
    await _writeRoot(root);
  }

  @override
  Future<DateTime?> lastSyncedAt() async {
    final syncStates = (await _readRoot())['syncStates'];
    if (syncStates is! Map<String, dynamic>) {
      return null;
    }
    DateTime? latest;
    for (final entry in syncStates.values) {
      final raw = entry is Map<String, dynamic> ? entry['lastSyncedAt'] : null;
      final at = raw is String ? DateTime.tryParse(raw) : null;
      if (at != null &&
          at.millisecondsSinceEpoch != 0 &&
          (latest == null || at.isAfter(latest))) {
        latest = at;
      }
    }
    return latest;
  }

  @override
  Future<List<SenderAggregate>> loadAll() async {
    final root = await _readRoot();
    final rawList = root['senderAggregates'];
    if (rawList is! List<dynamic>) {
      return const <SenderAggregate>[];
    }
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(SenderAggregate.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> saveAll(List<SenderAggregate> aggregates) async {
    final root = await _readRoot();
    root['senderAggregates'] =
        aggregates.map((item) => item.toJson()).toList(growable: false);
    await _writeRoot(root);
  }

  /// Rewrites data written by older builds: drops full unsubscribe targets
  /// (only method and host are kept) and reduces tokenised sender addresses
  /// to their domain. Returns `true` when anything was rewritten.
  Future<bool> scrubLegacyUnsubscribeTargets() async {
    final root = await _readRoot();
    final rawList = root['senderAggregates'];
    if (rawList is! List<dynamic>) {
      return false;
    }
    final hasLegacy = rawList.whereType<Map<String, dynamic>>().any(
          (entry) =>
              SenderAggregate.legacyTargetKeys.any(entry.containsKey) ||
              _hasTokenisedAddress(entry),
        );
    if (!hasLegacy) {
      return false;
    }
    await saveAll(await loadAll());
    return true;
  }

  static bool _hasTokenisedAddress(Map<String, dynamic> entry) {
    final address = entry['senderAddress'];
    return address is String && privacySafeSenderAddress(address) != address;
  }

  @override
  Future<void> clearAll() async {
    final file = _file;
    if (await file.exists()) {
      await file.delete();
    }
  }
}
