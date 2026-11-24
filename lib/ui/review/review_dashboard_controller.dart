import 'package:flutter/foundation.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/inbox_analysis_engine.dart';
import '../../analysis/sender_category.dart';
import '../../core/models/message_header.dart';
import '../../core/models/unsubscribe_method.dart';
import '../../data/local_sync_state_store.dart';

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
    InboxAnalysisEngine analysisEngine = const InboxAnalysisEngine(),
    Future<List<MessageHeader>> Function()? scanMailbox,
  })  : _aggregateStore = aggregateStore,
        _analysisEngine = analysisEngine,
        _scanMailbox = scanMailbox,
        _result = initialResult,
        _stage = initialStage ?? _defaultStageFor(initialResult);

  static ReviewFlowStage _defaultStageFor(InboxAnalysisResult? result) {
    if (result == null || result.senders.isEmpty) {
      return ReviewFlowStage.empty;
    }
    return ReviewFlowStage.summary;
  }

  final SenderAggregateStore? _aggregateStore;
  final InboxAnalysisEngine _analysisEngine;
  final Future<List<MessageHeader>> Function()? _scanMailbox;

  ReviewFlowStage _stage;
  InboxAnalysisResult? _result;
  SenderCategory? _selectedCategory;
  String _searchQuery = '';
  SenderSortOption _sortOption = SenderSortOption.noisiest;
  String? _errorMessage;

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

  /// Non-sensitive status error message if a local scan or load failed.
  String? get errorMessage => _errorMessage;

  /// Whether a scan callback is wired to run on demand.
  bool get canScan => _scanMailbox != null;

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
    _errorMessage = null;
    _stage = ReviewFlowStage.loading;
    notifyListeners();
  }

  /// Applies [analysisResult] and opens Scan Summary after the first scan.
  void applyScanResult(
    InboxAnalysisResult analysisResult, {
    bool isFirstScan = true,
  }) {
    _result = analysisResult;
    _errorMessage = null;
    _pruneSelections();
    _invalidateCache();
    if (analysisResult.senders.isEmpty) {
      _stage = ReviewFlowStage.empty;
    } else if (isFirstScan) {
      _stage = ReviewFlowStage.summary;
    } else {
      _stage = ReviewFlowStage.dashboard;
    }
    notifyListeners();
  }

  /// Loads previously saved per-sender aggregates without network calls.
  Future<void> loadFromAggregateStore({
    bool showSummaryWhenLoaded = false,
  }) async {
    final store = _aggregateStore;
    if (store == null) {
      return;
    }
    beginLoading();
    try {
      final aggregates = await store.loadAll();
      final result = InboxAnalysisEngine.resultFromAggregates(aggregates);
      applyScanResult(result, isFirstScan: showSummaryWhenLoaded);
    } on Object {
      _errorMessage = 'Could not load saved scan results.';
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    }
  }

  /// Runs a local header scan via the injected callback and persists results.
  Future<void> scanInbox({bool isFirstScan = true}) async {
    final fetch = _scanMailbox;
    if (fetch == null) {
      return;
    }
    beginLoading();
    try {
      final headers = await fetch();
      final store = _aggregateStore;
      final InboxAnalysisResult computed;
      if (store != null) {
        computed = await _analysisEngine.analyzeAndPersist(
          headers,
          aggregateStore: store,
        );
      } else {
        computed = await _analysisEngine.analyze(headers);
      }
      applyScanResult(computed, isFirstScan: isFirstScan);
    } on Object {
      _errorMessage = 'Could not complete local inbox scan.';
      _stage = hasResults ? ReviewFlowStage.dashboard : ReviewFlowStage.empty;
      notifyListeners();
    }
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

    final store = _aggregateStore;
    if (store != null) {
      await store.saveAll(nextResult.aggregates);
    }
  }

  /// Wipes in-memory review results and selection state back to empty.
  void reset() {
    _result = null;
    _selectedCategory = null;
    _searchQuery = '';
    _errorMessage = null;
    _selections.clear();
    _invalidateCache();
    _stage = ReviewFlowStage.empty;
    notifyListeners();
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
