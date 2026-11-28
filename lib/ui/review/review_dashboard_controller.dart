import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/inbox_analysis_engine.dart';
import '../../analysis/sender_category.dart';
import '../../core/errors/app_exception.dart';
import '../../core/models/message_header.dart';
import '../../core/models/provider_credentials.dart';
import '../../core/models/sync_state.dart';
import '../../core/models/unsubscribe_method.dart';
import '../../core/models/unsubscribe_record.dart';
import '../../data/app_local_data_store.dart';
import '../../data/local_sync_state_store.dart';
import '../../data/secure_credential_store.dart';
import '../../data/sync_state_repository.dart';
import '../../providers/email_provider.dart';
import '../../providers/imap/cancellation_token.dart';
import '../../providers/imap/imap_config.dart';
import '../../providers/imap/imap_fetch_result.dart';
import '../../providers/imap/imap_reader_service.dart';
import '../../providers/provider_preset.dart';
import '../../unsubscribe/unsubscribe_session.dart';

/// Callback fetching mailbox headers with cancellation and progress hooks.
typedef ScanMailboxWithProgress = Future<List<MessageHeader>> Function(
  CancellationToken cancellationToken,
  void Function(HeaderSyncProgress progress) onProgress,
);

typedef _ResolvedStores = ({
  SenderAggregateStore? aggregateStore,
  SyncStateRepository? syncStateRepository,
});

/// Fetches headers newer than [start] from the mailbox described by
/// [config]. The default implementation uses [ImapReaderService] (TLS,
/// read-only `EXAMINE` + `BODY.PEEK`); tests inject a scripted mailbox.
typedef MailboxHeaderFetcher = Future<ImapFetchResult> Function({
  required ImapConfig config,
  required SyncState start,
  required CancellationToken cancellationToken,
  required void Function(HeaderSyncProgress progress) onProgress,
});

typedef _FetchedHeaders = ({
  List<MessageHeader> headers,
  bool incremental,
  SyncState? syncState,
});

typedef _StoredCred = ({
  String providerId,
  ProviderCredentials credentials,
});

/// Current visual stage displayed on the Review tab.
enum ReviewFlowStage {
  /// No scan results or stored aggregates yet.
  empty,

  /// Scanning headers or loading saved aggregates on-device.
  loading,

  /// Free post-scan summary shown immediately after the first scan finishes.
  summary,

  /// Interactive categorized sender review dashboard.
  dashboard,
}

/// Specific empty or recovery reason surfaced by [ReviewDashboardController].
enum ReviewScanIssue {
  /// Initial idle state before any scan has run.
  none,

  /// Mailbox scan completed with zero senders or messages found.
  noResults,

  /// Mailbox scan failed because the device is offline or timed out.
  offline,

  /// Mail provider rejected stored credentials (for example expired password).
  authFailed,

  /// No mailbox credentials are stored on this device (never connected, or
  /// wiped), so there is nothing to scan until a mailbox is connected.
  noCredentials,

  /// Previously saved scan results could not be read from the device.
  loadFailed,

  /// User cancelled the active scan before completion.
  cancelled,

  /// Unexpected connection, TLS, or server error.
  otherError,
}

/// Sort orders supported by [ReviewDashboardController].
enum SenderSortOption {
  /// Order by highest weighted inbox noise contribution descending.
  noisiest,

  /// Order by total observed message count descending.
  mostMessages,

  /// Order by estimated emails per month descending.
  highestFrequency,

  /// Order by most recently received message descending.
  mostRecent,

  /// Order alphabetically by display name or primary email address.
  alphabetical,
}

/// User triage decision for a grouped sender (selection state only).
enum SenderSelectionState {
  /// No decision made yet.
  undecided,

  /// User marked this sender as a favourite to keep.
  keep,

  /// User selected this sender to unsubscribe later (Step 8).
  unsubscribe,
}

/// State and selection coordinator for Step 5 Scan Summary and Review UI.
final class ReviewDashboardController extends ChangeNotifier {
  /// Creates a [ReviewDashboardController].
  ReviewDashboardController({
    InboxAnalysisResult? initialResult,
    ReviewFlowStage? initialStage,
    SenderAggregateStore? aggregateStore,
    SyncStateRepository? syncStateRepository,
    CredentialStore? credentialStore,
    ImapClientFactory? clientFactory,
    InboxAnalysisEngine analysisEngine = const InboxAnalysisEngine(),
    String? activeProviderId,
    bool? initialHasCredentials,
    Future<List<MessageHeader>> Function()? scanMailbox,
    ScanMailboxWithProgress? scanMailboxProgress,
    @visibleForTesting MailboxHeaderFetcher? headerFetcher,
  })  : _aggregateStore = aggregateStore,
        _headerFetcher = headerFetcher,
        _syncStateRepository = syncStateRepository,
        _credentialStore = credentialStore,
        _clientFactory = clientFactory,
        _analysisEngine = analysisEngine,
        _activeProviderId = activeProviderId,
        _scanMailbox = scanMailbox,
        _scanMailboxProgress = scanMailboxProgress,
        _hasStoredCredentials = initialHasCredentials ??
            (credentialStore == null &&
                (scanMailbox != null || scanMailboxProgress != null)),
        _result = initialResult,
        _stage = initialStage ?? _defaultStageFor(initialResult);

  static ReviewFlowStage _defaultStageFor(InboxAnalysisResult? result) {
    if (result == null || result.senders.isEmpty) {
      return ReviewFlowStage.empty;
    }
    return ReviewFlowStage.summary;
  }

  final SenderAggregateStore? _aggregateStore;
  final SyncStateRepository? _syncStateRepository;
  final CredentialStore? _credentialStore;
  final ImapClientFactory? _clientFactory;
  final InboxAnalysisEngine _analysisEngine;
  final Future<List<MessageHeader>> Function()? _scanMailbox;
  final ScanMailboxWithProgress? _scanMailboxProgress;
  final MailboxHeaderFetcher? _headerFetcher;

  ReviewFlowStage _stage;
  InboxAnalysisResult? _result;
  SenderCategory? _selectedCategory;
  String _searchQuery = '';
  SenderSortOption _sortOption = SenderSortOption.noisiest;
  String? _activeProviderId;
  bool _hasStoredCredentials;
  HeaderSyncProgress? _scanProgress;
  ReviewScanIssue _scanIssue = ReviewScanIssue.none;
  CancellationToken? _activeCancellationToken;
  int _scanRunId = 0;
  bool _forceFullScan = false;
  bool _memoryOnlyStorage = false;

  static const String _scanFolder = 'INBOX';

  final Map<String, SenderSelectionState> _selections = {};

  bool _cacheValid = false;
  List<SenderAnalysis> _cachedFiltered = const [];
  Map<SenderCategory, int> _cachedCategoryCounts = const {};

  /// Active stage in the Review tab flow.
  ReviewFlowStage get stage => _stage;

  /// Latest inbox analysis result, if a scan or store load has completed.
  InboxAnalysisResult? get result => _result;

  /// Active category filter (`null` means all categories).
  SenderCategory? get selectedCategory => _selectedCategory;

  /// Active search text used to filter sender names, domains, or list IDs.
  String get searchQuery => _searchQuery;

  /// Active sort order for [filteredSenders].
  SenderSortOption get sortOption => _sortOption;

  /// Specific outcome or error category for empty/banner recovery UI.
  ReviewScanIssue get scanIssue => _scanIssue;

  /// Live header synchronization progress while scanning, if available.
  HeaderSyncProgress? get scanProgress => _scanProgress;

  /// Whether stored mailbox credentials are available to permit scanning.
  bool get hasStoredCredentials => _hasStoredCredentials;

  /// Whether results are kept for this session only because the device
  /// cannot protect them on disk (for example: no device passcode).
  bool get isMemoryOnlyStorage => _memoryOnlyStorage;

  Future<void> _refreshStorageMode(SenderAggregateStore? store) async {
    if (store is! LocalStorageMode) {
      return;
    }
    try {
      final memoryOnly = await (store as LocalStorageMode).isMemoryOnly();
      if (memoryOnly != _memoryOnlyStorage) {
        _memoryOnlyStorage = memoryOnly;
        notifyListeners();
      }
    } on Object {
      // Storage unavailable: load/scan report their own errors.
    }
  }

  /// Whether a scan is currently running and can be cancelled by the user.
  bool get canCancelScan =>
      _stage == ReviewFlowStage.loading && _activeCancellationToken != null;

  /// Whether a scan callback or IMAP credential store can run on demand.
  bool get canScan => _hasStoredCredentials;

  /// Whether any analyzed senders are currently loaded.
  bool get hasResults => _result != null && _result!.senders.isNotEmpty;

  /// Whether search or category filtering is currently narrowing results.
  bool get hasActiveFilters {
    return _selectedCategory != null || _searchQuery.trim().isNotEmpty;
  }

  /// All grouped senders from the latest analysis.
  List<SenderAnalysis> get senders {
    return _result?.senders ?? const <SenderAnalysis>[];
  }

  /// Number of recurring subscription or mailing-list senders discovered.
  int get subscriptionsFound {
    var count = 0;
    for (final sender in senders) {
      final hasUnsub = sender.unsubscribeMethod != UnsubscribeMethod.none;
      final isSubCat = _isSubscriptionCategory(sender.effectiveCategory);
      if (hasUnsub || isSubCat) {
        count++;
      }
    }
    return count;
  }

  /// Estimated total emails per month across all grouped senders.
  double get totalMonthlyEmails {
    var total = 0.0;
    for (final sender in senders) {
      total += sender.emailsPerMonth;
    }
    return (total * 100).round() / 100.0;
  }

  /// Overall inbox Noise Score (`0..100`).
  int get noiseScore => _result?.noiseScore ?? 0;

  /// Qualitative Noise Score band.
  InboxNoiseLevel get noiseLevel {
    return _result?.noiseLevel ?? InboxNoiseLevel.calm;
  }

  /// Top 5 noisiest senders shown on the free Scan Summary screen.
  List<SenderAnalysis> get topFiveSenders {
    final top = _result?.topNoisiestSenders ?? const <SenderAnalysis>[];
    return top.take(5).toList(growable: false);
  }

  /// Count of senders per effective [SenderCategory].
  Map<SenderCategory, int> get categoryCounts {
    _ensureCache();
    return _cachedCategoryCounts;
  }

  /// Senders matching [selectedCategory] and [searchQuery], ordered by
  /// [sortOption]. Cached so toggling selections stays O(1) for large sets.
  List<SenderAnalysis> get filteredSenders {
    _ensureCache();
    return _cachedFiltered;
  }

  /// Number of senders marked to keep as favourites.
  int get keepCount => _countByState(SenderSelectionState.keep);

  /// Number of senders selected to unsubscribe.
  int get unsubscribeCount => _countByState(SenderSelectionState.unsubscribe);

  /// All senders currently selected to unsubscribe in sorted order.
  List<SenderAnalysis> get selectedToUnsubscribeSenders {
    final selected = <SenderAnalysis>[];
    for (final sender in senders) {
      if (selectionFor(sender.senderKey) == SenderSelectionState.unsubscribe) {
        selected.add(sender);
      }
    }
    return List<SenderAnalysis>.unmodifiable(selected);
  }

  /// Selection state for [senderKey].
  SenderSelectionState selectionFor(String senderKey) {
    return _selections[senderKey] ?? SenderSelectionState.undecided;
  }

  /// Number of kept favourites in [category] (`null` counts across all).
  int keptCountForCategory(SenderCategory? category) {
    var count = 0;
    for (final sender in senders) {
      if (category != null && sender.effectiveCategory != category) {
        continue;
      }
      if (selectionFor(sender.senderKey) == SenderSelectionState.keep) {
        count++;
      }
    }
    return count;
  }

  /// Count of non-kept senders in [category] eligible for bulk-select.
  int remainingCountForCategory(SenderCategory? category) {
    var count = 0;
    for (final sender in senders) {
      if (category != null && sender.effectiveCategory != category) {
        continue;
      }
      if (selectionFor(sender.senderKey) != SenderSelectionState.keep) {
        count++;
      }
    }
    return count;
  }

  /// Updates the active connected provider hint used to resolve credentials.
  void setActiveProviderId(String? providerId) {
    _activeProviderId = providerId;
  }

  /// Explicitly updates stored-credential availability (for session changes).
  void setHasStoredCredentials(bool value) {
    if (_hasStoredCredentials == value) {
      return;
    }
    _hasStoredCredentials = value;
    notifyListeners();
  }

  /// Checks [CredentialStore] to refresh whether scanning is permitted.
  Future<bool> refreshCredentialStatus() async {
    final store = _credentialStore;
    if (store == null) {
      return _hasStoredCredentials;
    }
    var found = false;
    try {
      final matched = await _findStoredCredential(store);
      found = matched != null;
    } on Object catch (_) {
      found = false;
    }
    if (_hasStoredCredentials != found) {
      _hasStoredCredentials = found;
      notifyListeners();
    }
    return found;
  }

  /// Moves from the free Scan Summary screen to the Review dashboard.
  void openDashboard() {
    if (!hasResults) {
      _stage = ReviewFlowStage.empty;
    } else {
      _stage = ReviewFlowStage.dashboard;
    }
    notifyListeners();
  }

  /// Returns to the free Scan Summary snapshot if results are available.
  void openSummary() {
    if (!hasResults) {
      return;
    }
    _stage = ReviewFlowStage.summary;
    notifyListeners();
  }

  /// Switches to loading skeleton state prior to an async scan.
  void beginLoading() {
    _scanIssue = ReviewScanIssue.none;
    _stage = ReviewFlowStage.loading;
    notifyListeners();
  }

  /// Applies [analysisResult] and opens Scan Summary after the first scan.
  void applyScanResult(
    InboxAnalysisResult analysisResult, {
    bool isFirstScan = true,
  }) {
    _result = analysisResult;
    _scanProgress = null;
    _pruneSelections();
    _invalidateCache();
    if (analysisResult.senders.isEmpty) {
      _scanIssue = ReviewScanIssue.noResults;
      _stage = ReviewFlowStage.empty;
    } else {
      _scanIssue = ReviewScanIssue.none;
      _stage =
          isFirstScan ? ReviewFlowStage.summary : ReviewFlowStage.dashboard;
    }
    notifyListeners();
  }

  /// Dismisses any transient banner issue while staying in the current view.
  void clearScanIssue() {
    if (_scanIssue == ReviewScanIssue.none) {
      return;
    }
    _scanIssue = ReviewScanIssue.none;
    notifyListeners();
  }

  /// Requests cancellation of an active mailbox scan and restores view state.
  void cancelScan() {
    final token = _activeCancellationToken;
    if (token != null && !token.isCancelled) {
      token.cancel();
    }
    if (_stage == ReviewFlowStage.loading) {
      _activeCancellationToken = null;
      _scanProgress = null;
      _scanIssue = ReviewScanIssue.cancelled;
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    }
  }

  /// Loads previously saved per-sender aggregates without network calls.
  Future<void> loadFromAggregateStore({
    bool showSummaryWhenLoaded = false,
    bool quietIfEmpty = false,
  }) async {
    final stores = await _resolveStores();
    final store = stores.aggregateStore;
    if (store == null) {
      return;
    }
    await _refreshStorageMode(store);
    if (!quietIfEmpty) {
      beginLoading();
    }
    try {
      final aggregates = await store.loadAll();
      if (aggregates.isEmpty && quietIfEmpty) {
        return;
      }
      final loaded = InboxAnalysisEngine.resultFromAggregates(aggregates);
      _result = loaded;
      _scanProgress = null;
      _scanIssue = ReviewScanIssue.none;
      _pruneSelections();
      _invalidateCache();
      if (loaded.senders.isEmpty) {
        _stage = ReviewFlowStage.empty;
      } else if (showSummaryWhenLoaded) {
        _stage = ReviewFlowStage.summary;
      } else {
        _stage = ReviewFlowStage.dashboard;
      }
      notifyListeners();
    } on Object {
      if (quietIfEmpty) {
        return;
      }
      _scanIssue = ReviewScanIssue.loadFailed;
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    }
  }

  /// Runs a local header scan via callback or IMAP and persists aggregates.
  Future<void> scanInbox({bool isFirstScan = true}) async {
    if (!canScan) {
      await refreshCredentialStatus();
      if (!canScan) {
        return;
      }
    }

    final runId = ++_scanRunId;
    final token = CancellationToken();
    _activeCancellationToken = token;
    _scanProgress = null;
    beginLoading();

    try {
      final stores = await _resolveStores();
      final aggStore = stores.aggregateStore;
      await _refreshStorageMode(aggStore);
      final List<MessageHeader> headers;
      var incremental = false;
      SyncState? nextSyncState;

      if (_scanMailboxProgress != null) {
        headers = await _scanMailboxProgress(token, (progress) {
          if (_scanRunId == runId && !token.isCancelled) {
            _scanProgress = progress;
            notifyListeners();
          }
        });
      } else if (_scanMailbox != null) {
        headers = await _scanMailbox();
      } else {
        final fetched = await _fetchHeadersOverImap(
          runId: runId,
          token: token,
          stores: stores,
        );
        headers = fetched.headers;
        incremental = fetched.incremental;
        nextSyncState = fetched.syncState;
      }

      token.throwIfCancelled();
      if (_scanRunId != runId) {
        return;
      }

      // Last cancellation point. From here the aggregates and then the sync
      // checkpoint are saved back to back: a checkpoint must never advance
      // past messages whose aggregates were not saved (they would be skipped
      // forever), and cancelling before this point saves nothing at all.
      final InboxAnalysisResult computed;
      if (aggStore != null) {
        computed = await _analysisEngine.analyzeAndPersist(
          headers,
          aggregateStore: aggStore,
          mergeWithExisting: incremental,
        );
      } else {
        computed = await _analysisEngine.analyze(headers);
      }
      if (nextSyncState != null) {
        await stores.syncStateRepository?.save(nextSyncState);
      }
      _forceFullScan = false;

      if (_scanRunId != runId) {
        return;
      }
      _activeCancellationToken = null;
      applyScanResult(
        computed,
        isFirstScan: isFirstScan && !hasResults,
      );
    } on ImapCancelledException {
      if (_scanRunId != runId) {
        return;
      }
      _activeCancellationToken = null;
      _scanProgress = null;
      _scanIssue = ReviewScanIssue.cancelled;
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    } on _NoStoredCredentials {
      if (_scanRunId != runId) {
        return;
      }
      _activeCancellationToken = null;
      _scanProgress = null;
      _scanIssue = ReviewScanIssue.noCredentials;
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    } on AuthFailed {
      if (_scanRunId != runId) {
        return;
      }
      _activeCancellationToken = null;
      _scanProgress = null;
      _scanIssue = ReviewScanIssue.authFailed;
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    } on NetworkError {
      _handleOfflineFailure(runId);
    } on TimeoutError {
      _handleOfflineFailure(runId);
    } on SocketException {
      _handleOfflineFailure(runId);
    } on Object {
      if (_scanRunId != runId) {
        return;
      }
      _activeCancellationToken = null;
      _scanProgress = null;
      _scanIssue = ReviewScanIssue.otherError;
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    }
  }

  void _handleOfflineFailure(int runId) {
    if (_scanRunId != runId) {
      return;
    }
    _activeCancellationToken = null;
    _scanProgress = null;
    _scanIssue = ReviewScanIssue.offline;
    _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
    notifyListeners();
  }

  Future<_FetchedHeaders> _fetchHeadersOverImap({
    required int runId,
    required CancellationToken token,
    required _ResolvedStores stores,
  }) async {
    final credStore = _credentialStore ?? SecureCredentialStore();
    final matched = await _findStoredCredential(credStore);
    if (matched == null) {
      _hasStoredCredentials = false;
      throw const _NoStoredCredentials();
    }

    final host = _resolveHost(matched.providerId, matched.credentials);
    if (host == null || host.isEmpty) {
      throw const ProviderConnectionException(
        'Missing IMAP host for stored provider credentials.',
      );
    }

    final config = ImapConfig(
      host: host,
      port: matched.credentials.port,
      email: matched.credentials.email,
      appPassword: matched.credentials.secret,
      providerId: matched.providerId,
    );

    final saved = await _usableCheckpoint(config.providerId, stores);
    final startState = saved ??
        SyncState(
          providerId: config.providerId,
          folder: _scanFolder,
          uidValidity: 0,
          lastSyncedUid: 0,
          lastSyncedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
    void onProgress(HeaderSyncProgress progress) {
      if (_scanRunId == runId && !token.isCancelled) {
        _scanProgress = progress;
        notifyListeners();
      }
    }

    final fetcher = _headerFetcher;
    final ImapFetchResult fetchResult;
    if (fetcher != null) {
      fetchResult = await fetcher(
        config: config,
        start: startState,
        cancellationToken: token,
        onProgress: onProgress,
      );
    } else {
      final imap = ImapReaderService(
        config: config,
        credentialStore: credStore,
        syncStateRepository: stores.syncStateRepository,
        aggregateStore: stores.aggregateStore,
        clientFactory: _clientFactory,
      );
      fetchResult = await imap.fetchNewHeaders(
        startState,
        cancellationToken: token,
        onProgress: onProgress,
      );
    }
    // Incremental only if the server kept the same UIDVALIDITY; otherwise the
    // reader re-fetched everything and the saved aggregates must be replaced.
    final incremental =
        saved != null && fetchResult.syncState.uidValidity == saved.uidValidity;
    return (
      headers: fetchResult.messages
          .map((message) => message.toMessageHeader())
          .toList(growable: false),
      incremental: incremental,
      syncState: fetchResult.syncState,
    );
  }

  /// The saved incremental-sync checkpoint for [providerId], or `null` when a
  /// full scan is required: after a (re)connection, when nothing has been
  /// synced yet, or when there are no saved aggregates to merge into.
  Future<SyncState?> _usableCheckpoint(
    String providerId,
    _ResolvedStores stores,
  ) async {
    final repository = stores.syncStateRepository;
    final aggregateStore = stores.aggregateStore;
    if (_forceFullScan || repository == null || aggregateStore == null) {
      return null;
    }
    try {
      final saved = await repository.load(providerId, _scanFolder);
      if (saved == null || saved.lastSyncedUid <= 0 || saved.uidValidity == 0) {
        return null;
      }
      final aggregates = await aggregateStore.loadAll();
      return aggregates.isEmpty ? null : saved;
    } on Object {
      return null;
    }
  }

  /// Makes the next scan a full one instead of continuing from the saved
  /// checkpoint. Called when a mailbox is (re)connected, because the saved
  /// checkpoint may belong to a different account on the same provider.
  /// Saved aggregates and category edits are kept; the full scan replaces the
  /// aggregates and re-applies the edits.
  void requireFullScan() {
    _forceFullScan = true;
  }

  Future<_ResolvedStores> _resolveStores() async {
    var aggStore = _aggregateStore;
    var syncRepo = _syncStateRepository;

    // A store that also keeps sync state (the file store, or an injected one)
    // serves both roles, so no second store is created on disk.
    if (aggStore is SyncStateRepository && syncRepo == null) {
      syncRepo = aggStore as SyncStateRepository;
    }

    if (aggStore == null || syncRepo == null) {
      try {
        final dir = await getApplicationSupportDirectory();
        final fileStore = FileLocalDataStore(dir);
        aggStore ??= fileStore;
        syncRepo ??= fileStore;
      } on Object catch (_) {
        // Fallback cleanly when platform support directory is unavailable.
      }
    }

    return (aggregateStore: aggStore, syncStateRepository: syncRepo);
  }

  Future<_StoredCred?> _findStoredCredential(CredentialStore store) async {
    final candidateIds = <String>[
      if (_activeProviderId != null) _activeProviderId!,
      for (final preset in ProviderPreset.builtIn) preset.providerId,
      'custom_imap',
    ];
    final visited = <String>{};
    for (final providerId in candidateIds) {
      if (!visited.add(providerId)) {
        continue;
      }
      final credentials = await store.read(providerId);
      if (credentials != null) {
        return (providerId: providerId, credentials: credentials);
      }
    }
    return null;
  }

  String? _resolveHost(String providerId, ProviderCredentials credentials) {
    final explicitHost = credentials.host;
    if (explicitHost != null && explicitHost.isNotEmpty) {
      return explicitHost;
    }
    for (final preset in ProviderPreset.builtIn) {
      if (preset.providerId == providerId) {
        return preset.host;
      }
    }
    return null;
  }

  /// Filters senders by [category] (`null` selects All).
  void setCategoryFilter(SenderCategory? category) {
    if (_selectedCategory == category) {
      return;
    }
    _selectedCategory = category;
    _invalidateCache();
    notifyListeners();
  }

  /// Filters senders by [query].
  void setSearchQuery(String query) {
    if (_searchQuery == query) {
      return;
    }
    _searchQuery = query;
    _invalidateCache();
    notifyListeners();
  }

  /// Updates the active sort order.
  void setSortOption(SenderSortOption option) {
    if (_sortOption == option) {
      return;
    }
    _sortOption = option;
    _invalidateCache();
    notifyListeners();
  }

  /// Resets search query and category filter back to All.
  void clearFilters() {
    if (!hasActiveFilters) {
      return;
    }
    _selectedCategory = null;
    _searchQuery = '';
    _invalidateCache();
    notifyListeners();
  }

  /// Explicitly sets selection [state] for [senderKey].
  void setSenderSelection(String senderKey, SenderSelectionState state) {
    final current = selectionFor(senderKey);
    if (current == state) {
      return;
    }
    if (state == SenderSelectionState.undecided) {
      _selections.remove(senderKey);
    } else {
      _selections[senderKey] = state;
    }
    notifyListeners();
  }

  /// Toggles favourite Keep status for [senderKey].
  void toggleKeep(String senderKey) {
    final current = selectionFor(senderKey);
    if (current == SenderSelectionState.keep) {
      setSenderSelection(senderKey, SenderSelectionState.undecided);
    } else {
      setSenderSelection(senderKey, SenderSelectionState.keep);
    }
  }

  /// Toggles Unsubscribe selection status for [senderKey].
  void toggleUnsubscribe(String senderKey) {
    final current = selectionFor(senderKey);
    if (current == SenderSelectionState.unsubscribe) {
      setSenderSelection(senderKey, SenderSelectionState.undecided);
    } else {
      setSenderSelection(senderKey, SenderSelectionState.unsubscribe);
    }
  }

  /// Marks every non-kept sender in [category] (or [selectedCategory] / all
  /// when both are `null`) as [SenderSelectionState.unsubscribe].
  int bulkSelectRestToUnsubscribe({SenderCategory? category}) {
    final targetCategory = category ?? _selectedCategory;
    var updated = 0;
    for (final sender in senders) {
      if (targetCategory != null) {
        if (sender.effectiveCategory != targetCategory) {
          continue;
        }
      }
      final key = sender.senderKey;
      final state = selectionFor(key);
      if (state != SenderSelectionState.keep) {
        if (state != SenderSelectionState.unsubscribe) {
          _selections[key] = SenderSelectionState.unsubscribe;
        }
        updated++;
      }
    }
    if (updated > 0) {
      notifyListeners();
    }
    return updated;
  }

  /// Clears all Unsubscribe selections while preserving kept favourites.
  void clearUnsubscribeSelections() {
    var removed = false;
    final keysToClear = <String>[];
    for (final entry in _selections.entries) {
      if (entry.value == SenderSelectionState.unsubscribe) {
        keysToClear.add(entry.key);
      }
    }
    for (final key in keysToClear) {
      _selections.remove(key);
      removed = true;
    }
    if (removed) {
      notifyListeners();
    }
  }

  /// Updates the local category override for [senderKey] and persists it if a
  /// [SenderAggregateStore] is attached. Pass `null` to reset to detected.
  Future<void> updateSenderCategory(
    String senderKey,
    SenderCategory? category,
  ) async {
    final current = _result;
    if (current == null) {
      return;
    }
    final nextResult = InboxAnalysisEngine.withCategoryOverride(
      current,
      senderKey: senderKey,
      category: category,
    );
    _result = nextResult;
    _invalidateCache();
    notifyListeners();

    // Use the injected store directly; resolve the default only when none was
    // given (resolving may touch the platform support directory).
    final store = _aggregateStore ?? (await _resolveStores()).aggregateStore;
    if (store != null) {
      await store.saveAll(nextResult.aggregates);
    }
  }

  /// Source of fresh unsubscribe headers for the stored mailbox (read-only
  /// IMAP over TLS), or an always-failing source when none is connected.
  Future<FreshUnsubscribeSource> createFreshUnsubscribeSource() async {
    final credStore = _credentialStore ?? SecureCredentialStore();
    try {
      final matched = await _findStoredCredential(credStore);
      final host = matched == null
          ? null
          : _resolveHost(matched.providerId, matched.credentials);
      if (matched == null || host == null || host.isEmpty) {
        return const UnavailableUnsubscribeSource();
      }
      return ImapFreshUnsubscribeSource(
        ImapReaderService(
          config: ImapConfig(
            host: host,
            port: matched.credentials.port,
            email: matched.credentials.email,
            appPassword: matched.credentials.secret,
            providerId: matched.providerId,
          ),
          credentialStore: credStore,
          clientFactory: _clientFactory,
        ),
      );
    } on Object {
      return const UnavailableUnsubscribeSource();
    }
  }

  /// Senders that sent mail after an unsubscribe request (found by a scan).
  List<SenderAnalysis> get stillReceivingSenders => <SenderAnalysis>[
        for (final sender in senders)
          if (sender.unsubscribeRecord.status ==
              UnsubscribeStatus.stillReceiving)
            sender,
      ];

  /// Applies unsubscribe [records] (keyed by sender key) and saves them
  /// through the aggregate store. Senders that were asked to stop leave the
  /// unsubscribe selection; senders that need attention stay selected.
  Future<void> recordUnsubscribeOutcomes(
    Map<String, UnsubscribeRecord> records,
  ) async {
    final current = _result;
    if (current == null || records.isEmpty) {
      return;
    }
    final next = InboxAnalysisEngine.withUnsubscribeRecords(current, {
      for (final entry in records.entries) entry.key.toLowerCase(): entry.value,
    });
    _result = next;
    for (final entry in records.entries) {
      if (entry.value.wasRequested &&
          selectionFor(entry.key) == SenderSelectionState.unsubscribe) {
        _selections.remove(entry.key);
      }
    }
    _invalidateCache();
    notifyListeners();

    final store = _aggregateStore ?? (await _resolveStores()).aggregateStore;
    if (store != null) {
      await store.saveAll(next.aggregates);
    }
  }

  /// Records that the Delete-account panel was opened for [senderKey] and
  /// saves it (the Finish summary counts these). Stores only the time.
  Future<void> markDeletionGuideOpened(String senderKey, {DateTime? at}) async {
    final current = _result;
    if (current == null) {
      return;
    }
    final next = InboxAnalysisEngine.withDeletionGuideOpened(current, {
      senderKey.toLowerCase(): (at ?? DateTime.now()).toUtc(),
    });
    _result = next;
    _invalidateCache();
    notifyListeners();

    final store = _aggregateStore ?? (await _resolveStores()).aggregateStore;
    if (store != null) {
      await store.saveAll(next.aggregates);
    }
  }

  /// Wipes in-memory review results and selection state back to empty.
  void reset() {
    _activeCancellationToken?.cancel();
    _activeCancellationToken = null;
    _scanRunId++;
    _result = null;
    _selectedCategory = null;
    _searchQuery = '';
    _scanProgress = null;
    _scanIssue = ReviewScanIssue.none;
    _selections.clear();
    _invalidateCache();
    _stage = ReviewFlowStage.empty;
    notifyListeners();
  }

  @override
  void dispose() {
    _activeCancellationToken?.cancel();
    _activeCancellationToken = null;
    super.dispose();
  }

  int _countByState(SenderSelectionState state) {
    var count = 0;
    for (final value in _selections.values) {
      if (value == state) {
        count++;
      }
    }
    return count;
  }

  void _pruneSelections() {
    final validKeys = <String>{};
    for (final sender in senders) {
      validKeys.add(sender.senderKey);
    }
    _selections.removeWhere((key, _) => !validKeys.contains(key));
  }

  void _invalidateCache() {
    _cacheValid = false;
  }

  void _ensureCache() {
    if (_cacheValid) {
      return;
    }
    final counts = <SenderCategory, int>{
      for (final category in SenderCategory.values) category: 0,
    };
    final needle = _searchQuery.trim().toLowerCase();
    final filtered = <SenderAnalysis>[];

    for (final sender in senders) {
      final effective = sender.effectiveCategory;
      counts[effective] = (counts[effective] ?? 0) + 1;

      if (_selectedCategory != null && effective != _selectedCategory) {
        continue;
      }
      if (needle.isNotEmpty && !_matchesSearch(sender, needle)) {
        continue;
      }
      filtered.add(sender);
    }

    filtered.sort((a, b) => _compareSenders(a, b, _sortOption));
    _cachedCategoryCounts = Map<SenderCategory, int>.unmodifiable(counts);
    _cachedFiltered = List<SenderAnalysis>.unmodifiable(filtered);
    _cacheValid = true;
  }

  static bool _matchesSearch(SenderAnalysis sender, String needle) {
    if (sender.primaryAddress.toLowerCase().contains(needle)) {
      return true;
    }
    if (sender.senderDomain.toLowerCase().contains(needle)) {
      return true;
    }
    final displayName = sender.displayName;
    if (displayName != null && displayName.toLowerCase().contains(needle)) {
      return true;
    }
    final listId = sender.listId;
    if (listId != null && listId.toLowerCase().contains(needle)) {
      return true;
    }
    return false;
  }

  static int _compareSenders(
    SenderAnalysis a,
    SenderAnalysis b,
    SenderSortOption option,
  ) {
    switch (option) {
      case SenderSortOption.noisiest:
        final byNoise = b.noiseContribution.compareTo(a.noiseContribution);
        if (byNoise != 0) {
          return byNoise;
        }
        return b.messageCount.compareTo(a.messageCount);
      case SenderSortOption.mostMessages:
        final byCount = b.messageCount.compareTo(a.messageCount);
        if (byCount != 0) {
          return byCount;
        }
        return b.emailsPerMonth.compareTo(a.emailsPerMonth);
      case SenderSortOption.highestFrequency:
        final byRate = b.emailsPerMonth.compareTo(a.emailsPerMonth);
        if (byRate != 0) {
          return byRate;
        }
        return b.messageCount.compareTo(a.messageCount);
      case SenderSortOption.mostRecent:
        final byDate = b.lastSeen.compareTo(a.lastSeen);
        if (byDate != 0) {
          return byDate;
        }
        return b.messageCount.compareTo(a.messageCount);
      case SenderSortOption.alphabetical:
        final nameA = _displayTitleFor(a).toLowerCase();
        final nameB = _displayTitleFor(b).toLowerCase();
        final byName = nameA.compareTo(nameB);
        if (byName != 0) {
          return byName;
        }
        return a.primaryAddress.compareTo(b.primaryAddress);
    }
  }

  static String _displayTitleFor(SenderAnalysis sender) {
    final name = sender.displayName?.trim();
    if (name != null && name.isNotEmpty) {
      return name;
    }
    if (sender.senderDomain.isNotEmpty) {
      return sender.senderDomain;
    }
    return sender.primaryAddress;
  }

  static bool _isSubscriptionCategory(SenderCategory category) {
    switch (category) {
      case SenderCategory.newsletters:
      case SenderCategory.promotions:
      case SenderCategory.social:
      case SenderCategory.jobAlerts:
      case SenderCategory.productUpdates:
      case SenderCategory.forums:
        return true;
      case SenderCategory.finance:
      case SenderCategory.travel:
      case SenderCategory.other:
        return false;
    }
  }
}

/// Thrown internally when a scan starts but no mailbox credentials are stored.
final class _NoStoredCredentials implements Exception {
  const _NoStoredCredentials();
}
