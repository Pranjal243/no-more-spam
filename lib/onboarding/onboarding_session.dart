import 'package:flutter/foundation.dart';

import '../data/local_sync_state_store.dart';
import '../data/secure_credential_store.dart';
import '../data/sync_state_repository.dart';
import 'provider_guides.dart';
import 'wizard_progress_store.dart';

/// Shared non-sensitive session state across Connect and Finish tabs.
final class OnboardingSessionController extends ChangeNotifier {
  /// Creates an [OnboardingSessionController].
  OnboardingSessionController({
    CredentialStore? credentialStore,
    SyncStateRepository? syncStateRepository,
    SenderAggregateStore? aggregateStore,
    WizardProgressStore? progressStore,
    ProviderGuide? initialConnectedGuide,
  })  : _credentialStore = credentialStore ?? SecureCredentialStore(),
        _syncStateRepository = syncStateRepository,
        _aggregateStore = aggregateStore,
        _progressStore = progressStore ?? FileWizardProgressStore(),
        _connectedGuide = initialConnectedGuide;

  final CredentialStore _credentialStore;
  final SyncStateRepository? _syncStateRepository;
  final SenderAggregateStore? _aggregateStore;
  final WizardProgressStore _progressStore;

  ProviderGuide? _connectedGuide;

  /// Currently connected provider guide, if verified in this session.
  ProviderGuide? get connectedGuide => _connectedGuide;

  /// Marks [guide] as verified and connected.
  void markConnected(ProviderGuide guide) {
    _connectedGuide = guide;
    _connectionCount++;
    notifyListeners();
  }

  int _connectionCount = 0;

  /// Increments every time a mailbox is (re)connected through the wizard.
  ///
  /// Listeners compare it to detect a fresh connection, after which a saved
  /// incremental-sync checkpoint may belong to a different account.
  int get connectionCount => _connectionCount;

  int _wipeCount = 0;

  /// Increments every time [wipeAll] runs, so listeners can drop in-memory
  /// results as well.
  int get wipeCount => _wipeCount;

  /// Removes the stored email address and app password only. Sender data,
  /// sync checkpoints and wizard progress stay.
  Future<void> disconnect() async {
    await _credentialStore.clearAll();
    _connectedGuide = null;
    notifyListeners();
  }

  /// Removes everything the app stored on this device: credentials (secure
  /// storage), sync checkpoints and sender aggregates (the sender data
  /// file), and wizard progress. Guides are read from the app bundle and
  /// kept in memory only, and the app keeps no preferences, so nothing else
  /// is on disk. Every step runs even if an earlier one fails; the first
  /// error is rethrown at the end.
  Future<void> wipeAll() async {
    Object? firstError;
    StackTrace? firstStack;
    Future<void> attempt(Future<void> Function() step) async {
      try {
        await step();
      } on Object catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
      }
    }

    await attempt(_credentialStore.clearAll);
    await attempt(() async => _syncStateRepository?.clearAll());
    await attempt(() async => _aggregateStore?.clearAll());
    await attempt(_progressStore.clear);
    _connectedGuide = null;
    _wipeCount++;
    notifyListeners();
    final error = firstError;
    if (error != null) {
      Error.throwWithStackTrace(error, firstStack!);
    }
  }
}
