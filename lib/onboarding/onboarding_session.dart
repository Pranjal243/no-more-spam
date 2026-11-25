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

  /// Clears stored credentials, local sync/aggregate stores, and wizard step.
  Future<void> wipeAll() async {
    await _credentialStore.clearAll();
    await _syncStateRepository?.clearAll();
    await _aggregateStore?.clearAll();
    await _progressStore.clear();
    _connectedGuide = null;
    notifyListeners();
  }
}
