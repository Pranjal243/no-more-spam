import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/models/sync_state.dart';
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
  });

  /// Deserializes a [SenderAggregate] from JSON.
  factory SenderAggregate.fromJson(Map<String, dynamic> json) {
    return SenderAggregate(
      senderAddress: json['senderAddress'] as String,
      displayName: json['displayName'] as String?,
      messageCount: json['messageCount'] as int,
      lastReceivedAt: DateTime.parse(json['lastReceivedAt'] as String),
      hasListUnsubscribe: json['hasListUnsubscribe'] as bool? ?? false,
      hasOneClickUnsubscribe:
          json['hasOneClickUnsubscribe'] as bool? ?? false,
    );
  }

  /// Normalized sender email address.
  final String senderAddress;

  /// Optional display name for UI grouping.
  final String? displayName;

  /// Total messages observed from this sender across synced batches.
  final int messageCount;

  /// Most recent message timestamp from this sender.
  final DateTime lastReceivedAt;

  /// Whether at least one message exposed a `List-Unsubscribe` header.
  final bool hasListUnsubscribe;

  /// Whether at least one message supported RFC 8058 one-click unsubscribe.
  final bool hasOneClickUnsubscribe;

  /// Serializes this aggregate without subjects or message bodies.
  Map<String, Object?> toJson() => <String, Object?>{
        'senderAddress': senderAddress,
        if (displayName != null) 'displayName': displayName,
        'messageCount': messageCount,
        'lastReceivedAt': lastReceivedAt.toUtc().toIso8601String(),
        'hasListUnsubscribe': hasListUnsubscribe,
        'hasOneClickUnsubscribe': hasOneClickUnsubscribe,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SenderAggregate &&
        other.senderAddress == senderAddress &&
        other.displayName == displayName &&
        other.messageCount == messageCount &&
        other.lastReceivedAt == lastReceivedAt &&
        other.hasListUnsubscribe == hasListUnsubscribe &&
        other.hasOneClickUnsubscribe == hasOneClickUnsubscribe;
  }

  @override
  int get hashCode => Object.hash(
        senderAddress,
        displayName,
        messageCount,
        lastReceivedAt,
        hasListUnsubscribe,
        hasOneClickUnsubscribe,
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

  @override
  Future<void> clearAll() async {
    final file = _file;
    if (await file.exists()) {
      await file.delete();
    }
  }
}
