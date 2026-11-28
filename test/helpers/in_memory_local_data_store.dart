import 'dart:convert';

import 'package:inbox_reset/inbox_reset.dart';

/// In-memory stand-in for [FileLocalDataStore] used by widget tests.
///
/// Real file I/O never completes inside the widget-test fake-async zone and
/// deadlocks the test, so widget tests inject this store through the
/// [SenderAggregateStore] and [SyncStateRepository] interfaces instead.
///
/// Every write is serialized exactly like [FileLocalDataStore] does
/// (`toJson` + `jsonEncode` into the same root shape), so [persistedJson]
/// shows byte-for-byte what would have been written to disk. Privacy
/// assertions such as "subjects are never persisted" stay meaningful.
final class InMemoryLocalDataStore
    implements SenderAggregateStore, SyncStateRepository {
  Map<String, dynamic> _root = <String, dynamic>{};

  /// JSON document that [FileLocalDataStore] would have written to disk.
  String get persistedJson => jsonEncode(_root);

  void _write(Map<String, dynamic> root) {
    // Round-trip through JSON so stored data matches on-disk semantics.
    _root = jsonDecode(jsonEncode(root)) as Map<String, dynamic>;
  }

  @override
  Future<List<SenderAggregate>> loadAll() async {
    final rawList = _root['senderAggregates'];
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
    _write(<String, dynamic>{
      ..._root,
      'senderAggregates':
          aggregates.map((item) => item.toJson()).toList(growable: false),
    });
  }

  @override
  Future<SyncState?> load(String providerId, String folder) async {
    final syncStates = _root['syncStates'];
    if (syncStates is! Map<String, dynamic>) {
      return null;
    }
    final entry = syncStates['$providerId::$folder'];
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
    final existing = _root['syncStates'];
    final syncStates = existing is Map<String, dynamic>
        ? Map<String, dynamic>.from(existing)
        : <String, dynamic>{};
    syncStates['${state.providerId}::${state.folder}'] = <String, Object?>{
      'providerId': state.providerId,
      'accountId': state.accountId,
      'folder': state.folder,
      'uidValidity': state.uidValidity,
      'lastSyncedUid': state.lastSyncedUid,
      'lastSyncedAt': state.lastSyncedAt.toUtc().toIso8601String(),
    };
    _write(<String, dynamic>{..._root, 'syncStates': syncStates});
  }

  @override
  Future<void> clearAll() async {
    _root = <String, dynamic>{};
  }

  @override
  Future<DateTime?> lastSyncedAt() async {
    final syncStates = _root['syncStates'];
    if (syncStates is! Map<String, dynamic>) {
      return null;
    }
    DateTime? latest;
    for (final entry in syncStates.values.whereType<Map<String, dynamic>>()) {
      final at = DateTime.tryParse(entry['lastSyncedAt'] as String? ?? '');
      if (at != null &&
          at.millisecondsSinceEpoch != 0 &&
          (latest == null || at.isAfter(latest))) {
        latest = at;
      }
    }
    return latest;
  }
}
