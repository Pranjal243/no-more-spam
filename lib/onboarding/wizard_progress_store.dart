import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/app_local_data_store.dart';

/// Non-sensitive snapshot of the user's current onboarding wizard position.
///
/// Never stores email addresses, passwords, or account identifiers.
@immutable
final class WizardProgress {
  /// Creates a [WizardProgress] pointing at [guideId] and [stepIndex].
  const WizardProgress({
    required this.guideId,
    required this.stepIndex,
  }) : assert(stepIndex >= 0, 'stepIndex must be non-negative');

  /// Deserializes a [WizardProgress] from JSON, returning `null` if invalid.
  static WizardProgress? fromJson(Map<String, dynamic> json) {
    final guideId = json['guideId'];
    final stepIndex = json['stepIndex'];
    if (guideId is! String ||
        guideId.trim().isEmpty ||
        stepIndex is! int ||
        stepIndex < 0) {
      return null;
    }
    return WizardProgress(guideId: guideId.trim(), stepIndex: stepIndex);
  }

  /// Active provider guide identifier (e.g. `gmail_imap`).
  final String guideId;

  /// Zero-based step index inside the guide.
  final int stepIndex;

  /// Serializes strictly [guideId] and [stepIndex].
  Map<String, Object?> toJson() => <String, Object?>{
        'guideId': guideId,
        'stepIndex': stepIndex,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is WizardProgress &&
        other.guideId == guideId &&
        other.stepIndex == stepIndex;
  }

  @override
  int get hashCode => Object.hash(guideId, stepIndex);
}

/// Persistence contract for non-sensitive onboarding wizard progress.
abstract interface class WizardProgressStore {
  /// Loads the last saved [WizardProgress], or `null` if none exists.
  Future<WizardProgress?> load();

  /// Persists [progress] (`guideId` and `stepIndex` only).
  Future<void> save(WizardProgress progress);

  /// Clears saved wizard progress.
  Future<void> clear();
}

/// In-memory [WizardProgressStore] suitable for unit and widget tests.
final class InMemoryWizardProgressStore implements WizardProgressStore {
  /// Creates an [InMemoryWizardProgressStore] with optional [initial] value.
  InMemoryWizardProgressStore({WizardProgress? initial}) : _current = initial;

  WizardProgress? _current;

  @override
  Future<WizardProgress?> load() async => _current;

  @override
  Future<void> save(WizardProgress progress) async {
    _current = progress;
  }

  @override
  Future<void> clear() async {
    _current = null;
  }
}

/// File-backed [WizardProgressStore] persisting only `guideId` and `stepIndex`.
///
/// When [storageMode] reports memory-only mode (device protection could not
/// be confirmed), progress is kept in memory and never written to disk, the
/// same as the sender data.
final class FileWizardProgressStore implements WizardProgressStore {
  /// Creates a [FileWizardProgressStore].
  FileWizardProgressStore({
    Future<Directory> Function()? directoryProvider,
    this.fileName = 'inbox_reset_wizard_progress.json',
    this.storageMode,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  /// Storage mode shared with the sender data store, if any.
  final LocalStorageMode? storageMode;

  Future<bool> _memoryOnly() async {
    final mode = storageMode;
    if (mode == null) {
      return false;
    }
    try {
      return await mode.isMemoryOnly();
    } on Object {
      return true;
    }
  }

  /// App-private directory filename.
  final String fileName;

  final Future<Directory> Function() _directoryProvider;
  WizardProgress? _fallback;

  Future<File?> _resolveFile() async {
    try {
      final dir = await _directoryProvider();
      return File('${dir.path}/$fileName');
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<WizardProgress?> load() async {
    if (await _memoryOnly()) {
      return _fallback;
    }
    final file = await _resolveFile();
    if (file == null) {
      return _fallback;
    }
    try {
      if (!await file.exists()) {
        return null;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return WizardProgress.fromJson(decoded);
    } on Object catch (_) {
      return _fallback;
    }
  }

  @override
  Future<void> save(WizardProgress progress) async {
    _fallback = progress;
    if (await _memoryOnly()) {
      return;
    }
    final file = await _resolveFile();
    if (file == null) {
      return;
    }
    try {
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(jsonEncode(progress.toJson()), flush: true);
    } on Object catch (_) {
      // Keep in-memory fallback when platform directory is unavailable.
    }
  }

  @override
  Future<void> clear() async {
    _fallback = null;
    final file = await _resolveFile();
    if (file == null) {
      return;
    }
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on Object catch (_) {
      // Ignore cleanup errors on already-removed file.
    }
  }
}
