import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/inbox_analysis_engine.dart';
import '../../analysis/sender_category.dart';
import '../../core/models/unsubscribe_record.dart';
import '../../data/local_sync_state_store.dart';
import '../../deletion/deletion_guide_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/link_opener.dart';
import '../../unsubscribe/unsubscribe_session.dart';
import '../review/review_dashboard_controller.dart';
import '../review/review_formatters.dart';
import '../review/review_loading_skeleton.dart';
import 'delete_account_panel.dart';
import 'scan_summary_screen.dart';
import 'unsubscribe_flow.dart';

typedef _CategoryChoice = ({bool reset, SenderCategory? category});

/// Interactive Step 5 Review screen coordinating the empty state, loading
/// skeleton, free post-scan summary, and lazy categorized sender dashboard.
class ReviewScreen extends StatefulWidget {
  /// Creates a [ReviewScreen].
  const ReviewScreen({
    this.controller,
    this.aggregateStore,
    this.analysisEngine = const InboxAnalysisEngine(),
    this.onScanRequested,
    this.onOpenStillReceiving,
    this.onOpenDeletionGuide,
    this.onProceedUnsubscribe,
    this.onOpenConnect,
    this.deletionGuideRepository,
    this.linkOpener,
    this.unsubscribeSessionFactory,
    super.key,
  });

  /// Optional external controller managing review and selection state.
  final ReviewDashboardController? controller;

  /// Optional persistent aggregate store loaded automatically when provided.
  final SenderAggregateStore? aggregateStore;

  /// Analysis engine used when scanning or rebuilding from stored aggregates.
  final InboxAnalysisEngine analysisEngine;

  /// Optional callback invoked when the user triggers a local scan.
  final Future<void> Function()? onScanRequested;

  /// Overrides the built-in Still receiving view.
  final VoidCallback? onOpenStillReceiving;

  /// Prominent entry point opening Step 7 (Account-deletion guides).
  final void Function(SenderAnalysis? sender)? onOpenDeletionGuide;

  /// Overrides the built-in confirm-and-unsubscribe flow.
  final void Function(List<SenderAnalysis> selected)? onProceedUnsubscribe;

  /// Optional callback returning to Connect when credentials expire.
  final VoidCallback? onOpenConnect;

  /// Source of account-deletion guides (defaults to the bundled guides).
  final DeletionGuideRepository? deletionGuideRepository;

  /// Opens official pages and guide feedback links in an in-app browser tab.
  final LinkOpener? linkOpener;

  /// Builds the unsubscribe batch; tests inject fakes. Defaults to fresh
  /// headers over read-only IMAP and real one-click/link/mail handling.
  @visibleForTesting
  final Future<UnsubscribeSession> Function(
    List<SenderAnalysis> senders,
    Future<void> Function(Map<String, UnsubscribeRecord> records) onRecords,
  )? unsubscribeSessionFactory;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen>
    with SingleTickerProviderStateMixin {
  late ReviewDashboardController _controller;
  late final bool _ownsController;
  late final TabController _tabController;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        ReviewDashboardController(
          aggregateStore: widget.aggregateStore,
          analysisEngine: widget.analysisEngine,
        );

    final initialTab = _tabIndexFor(_controller.selectedCategory);
    _tabController = TabController(
      length: 1 + SenderCategory.values.length,
      vsync: this,
      initialIndex: initialTab,
    );
    _searchController = TextEditingController(text: _controller.searchQuery);
    _controller.addListener(_onControllerChanged);

    if (_ownsController && widget.aggregateStore != null) {
      unawaited(_controller.loadFromAggregateStore());
    }
  }

  @override
  void didUpdateWidget(covariant ReviewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.controller;
    if (next != null && oldWidget.controller != next) {
      oldWidget.controller?.removeListener(_onControllerChanged);
      _controller = next;
      _controller.addListener(_onControllerChanged);
      _onControllerChanged();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  int _tabIndexFor(SenderCategory? category) {
    if (category == null) {
      return 0;
    }
    return 1 + SenderCategory.values.indexOf(category);
  }

  void _onControllerChanged() {
    final targetTab = _tabIndexFor(_controller.selectedCategory);
    if (_tabController.index != targetTab) {
      _tabController.index = targetTab;
    }
    if (_searchController.text != _controller.searchQuery) {
      _searchController.value = TextEditingValue(
        text: _controller.searchQuery,
        selection: TextSelection.collapsed(
          offset: _controller.searchQuery.length,
        ),
      );
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _handleTabTap(int index) {
    if (index == 0) {
      _controller.setCategoryFilter(null);
    } else {
      _controller.setCategoryFilter(SenderCategory.values[index - 1]);
    }
  }

  Future<void> _handleScan() async {
    final customScan = widget.onScanRequested;
    if (customScan != null) {
      await customScan();
      return;
    }
    await _controller.scanInbox();
  }

  void _handleStillReceiving([SenderAnalysis? sender]) {
    final callback = widget.onOpenStillReceiving;
    if (callback != null) {
      callback();
      return;
    }
    unawaited(
      showStillReceivingSheet(
        context,
        controller: _controller,
        focus: sender,
        onRescan: () => _controller.scanInbox(isFirstScan: false),
      ),
    );
  }

  late final DeletionGuideRepository _deletionGuides =
      widget.deletionGuideRepository ?? DeletionGuideRepository();

  void _handleDeleteAccount([SenderAnalysis? sender]) {
    final callback = widget.onOpenDeletionGuide;
    if (callback != null) {
      callback(sender);
      return;
    }
    if (sender != null) {
      unawaited(_controller.markDeletionGuideOpened(sender.senderKey));
    }
    final domain = sender?.senderDomain;
    unawaited(
      showDeleteAccountPanel(
        context,
        repository: _deletionGuides,
        linkOpener: widget.linkOpener ?? const UrlLauncherLinkOpener(),
        senderDomain: domain == null || domain.isEmpty ? null : domain,
      ),
    );
  }

  Future<void> _handleProceedUnsubscribe() async {
    final selected = _controller.selectedToUnsubscribeSenders;
    if (selected.isEmpty) {
      return;
    }
    final callback = widget.onProceedUnsubscribe;
    if (callback != null) {
      callback(selected);
      return;
    }
    final confirmed = await showUnsubscribeConfirmation(context, selected);
    if (!confirmed || !mounted) {
      return;
    }
    final factory = widget.unsubscribeSessionFactory ?? _defaultSession;
    final session = await factory(
      selected,
      _controller.recordUnsubscribeOutcomes,
    );
    if (!mounted) {
      session.dispose();
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => UnsubscribeResultsPage(session: session),
      ),
    );
  }

  Future<UnsubscribeSession> _defaultSession(
    List<SenderAnalysis> senders,
    Future<void> Function(Map<String, UnsubscribeRecord>) onRecords,
  ) async {
    return UnsubscribeSession(
      senders: senders,
      source: await _controller.createFreshUnsubscribeSource(),
      onRecords: onRecords,
    );
  }

  Future<void> _openCategoryPicker(SenderAnalysis sender) async {
    final l10n = AppLocalizations.of(context);
    final selectedChoice = await showModalBottomSheet<_CategoryChoice>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final sheetTheme = Theme.of(sheetContext);
        final detectedName = localizedCategoryLabel(
          l10n,
          sender.detectedCategory,
        );
        void closeWith(_CategoryChoice choice) {
          Navigator.of(sheetContext).pop(choice);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.reviewEditCategoryTitle,
                style: sheetTheme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                senderDisplayTitle(sender),
                style: sheetTheme.textTheme.bodyMedium?.copyWith(
                  color: sheetTheme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (sender.isUserOverridden) ...<Widget>[
                ListTile(
                  key: const Key('category_picker_reset_option'),
                  minTileHeight: 48,
                  leading: const Icon(Icons.restart_alt_outlined),
                  title: Text(l10n.reviewEditCategoryReset(detectedName)),
                  onTap: () => closeWith((reset: true, category: null)),
                ),
                const Divider(),
              ],
              for (final category in SenderCategory.values)
                _buildCategoryOption(
                  l10n: l10n,
                  category: category,
                  effectiveCategory: sender.effectiveCategory,
                  onPick: closeWith,
                ),
            ],
          ),
        );
      },
    );

    if (selectedChoice == null || !mounted) {
      return;
    }
    if (selectedChoice.reset) {
      await _controller.updateSenderCategory(sender.senderKey, null);
    } else if (selectedChoice.category != null) {
      await _controller.updateSenderCategory(
        sender.senderKey,
        selectedChoice.category,
      );
    }
  }

  Widget _buildCategoryOption({
    required AppLocalizations l10n,
    required SenderCategory category,
    required SenderCategory effectiveCategory,
    required void Function(_CategoryChoice choice) onPick,
  }) {
    final selected = category == effectiveCategory;
    final IconData leadingIcon;
    if (selected) {
      leadingIcon = Icons.radio_button_checked;
    } else {
      leadingIcon = Icons.radio_button_off;
    }
    return ListTile(
      key: Key('category_picker_option_${category.name}'),
      minTileHeight: 48,
      leading: Icon(leadingIcon),
      title: Text(localizedCategoryLabel(l10n, category)),
      selected: selected,
      onTap: () => onPick((reset: false, category: category)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stage = _buildStage(context);
    if (!_controller.isMemoryOnlyStorage) {
      return stage;
    }
    return Column(
      children: <Widget>[
        const _MemoryOnlyNotice(),
        Expanded(child: stage),
      ],
    );
  }

  Widget _buildStage(BuildContext context) {
    switch (_controller.stage) {
      case ReviewFlowStage.loading:
        return ReviewLoadingSkeleton(
          progress: _controller.scanProgress,
          onCancel: _controller.canCancelScan ? _controller.cancelScan : null,
        );
      case ReviewFlowStage.empty:
        return _ReviewEmptyState(
          scanIssue: _controller.scanIssue,
          canScan: _controller.hasStoredCredentials,
          onScan: _handleScan,
          onOpenConnect: widget.onOpenConnect,
        );
      case ReviewFlowStage.summary:
        return ScanSummaryScreen(
          subscriptionsFound: _controller.subscriptionsFound,
          totalMonthlyEmails: _controller.totalMonthlyEmails,
          noiseScore: _controller.noiseScore,
          noiseLevel: _controller.noiseLevel,
          topSenders: _controller.topFiveSenders,
          onReviewAndUnsubscribe: _controller.openDashboard,
        );
      case ReviewFlowStage.dashboard:
        return _buildDashboard(context);
    }
  }

  Widget _buildDashboard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filtered = _controller.filteredSenders;
    final counts = _controller.categoryCounts;
    final activeCategory = _controller.selectedCategory;
    final String activeCategoryLabel;
    if (activeCategory == null) {
      activeCategoryLabel = l10n.reviewCategoryAll;
    } else {
      activeCategoryLabel = localizedCategoryLabel(l10n, activeCategory);
    }
    final keptInCategory = _controller.keptCountForCategory(activeCategory);
    final restInCategory = _controller.remainingCountForCategory(
      activeCategory,
    );

    final indexByKey = <String, int>{
      for (var i = 0; i < filtered.length; i++) filtered[i].senderKey: i,
    };

    return Column(
      children: <Widget>[
        Expanded(
          child: CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // Wraps the buttons below the title when large text
                      // leaves no room, instead of squeezing the title.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          Text(
                            l10n.reviewPlaceholderTitle,
                            style: theme.textTheme.headlineSmall,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                key: const Key('review_rescan_button'),
                                tooltip: l10n.reviewRescanButton,
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                onPressed: _controller.hasStoredCredentials
                                    ? () => unawaited(_handleScan())
                                    : null,
                                icon: const Icon(Icons.refresh),
                              ),
                              const SizedBox(width: 4),
                              OutlinedButton.icon(
                                key: const Key('review_view_summary_button'),
                                onPressed: _controller.openSummary,
                                icon: const Icon(Icons.summarize_outlined),
                                label: Text(l10n.reviewViewSummaryButton),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_controller.scanIssue !=
                          ReviewScanIssue.none) ...<Widget>[
                        const SizedBox(height: 10),
                        _ScanIssueNoticeCard(
                          scanIssue: _controller.scanIssue,
                          onOpenConnect: widget.onOpenConnect,
                          onDismiss: _controller.clearScanIssue,
                        ),
                      ],
                      const SizedBox(height: 12),
                      _DashboardSummaryCards(
                        noiseScore: _controller.noiseScore,
                        noiseLevel: _controller.noiseLevel,
                        sendersFound: _controller.senders.length,
                        monthlyEmails: _controller.totalMonthlyEmails,
                      ),
                      const SizedBox(height: 14),
                      _ProminentEntryPointsRow(
                        onStillReceiving: _handleStillReceiving,
                        onDeleteAccount: _handleDeleteAccount,
                      ),
                      const SizedBox(height: 12),
                      _CategoryTabStrip(
                        controller: _tabController,
                        totalCount: _controller.senders.length,
                        counts: counts,
                        onTabTap: _handleTabTap,
                      ),
                      const SizedBox(height: 12),
                      _SearchAndSortBar(
                        searchController: _searchController,
                        searchQuery: _controller.searchQuery,
                        sortOption: _controller.sortOption,
                        onSearchChanged: _controller.setSearchQuery,
                        onClearSearch: () {
                          _searchController.clear();
                          _controller.setSearchQuery('');
                        },
                        onSortChanged: _controller.setSortOption,
                      ),
                      const SizedBox(height: 12),
                      // Keeping favourites is per category: bulk-selecting
                      // "the rest" of All would also select finance, travel
                      // and other senders the user never looked at.
                      if (activeCategory == null)
                        Row(
                          key: const Key('review_keep_prompt_hint'),
                          children: <Widget>[
                            Icon(
                              Icons.star_outline,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.reviewKeepPromptPickCategory,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        _KeepFavoritesPromptCard(
                          categoryLabel: activeCategoryLabel,
                          keptCount: keptInCategory,
                          remainingCount: restInCategory,
                          onBulkSelectRest: () {
                            _controller.bulkSelectRestToUnsubscribe();
                          },
                        ),
                    ],
                  ),
                ),
              ),
              if (filtered.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  sliver: SliverToBoxAdapter(
                    child: _FilteredEmptyState(
                      onClearFilters: () {
                        _searchController.clear();
                        _controller.clearFilters();
                      },
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  sliver: SliverList.builder(
                    itemCount: filtered.length,
                    findChildIndexCallback: (key) {
                      if (key is ValueKey<String>) {
                        return indexByKey[key.value];
                      }
                      return null;
                    },
                    itemBuilder: (context, index) {
                      final sender = filtered[index];
                      final selection = _controller.selectionFor(
                        sender.senderKey,
                      );
                      return _SenderDashboardCard(
                        key: ValueKey<String>(sender.senderKey),
                        sender: sender,
                        selection: selection,
                        onToggleKeep: () {
                          _controller.toggleKeep(sender.senderKey);
                        },
                        onToggleUnsubscribe: () {
                          _controller.toggleUnsubscribe(sender.senderKey);
                        },
                        onEditCategory: () {
                          unawaited(_openCategoryPicker(sender));
                        },
                        onStillReceiving: () => _handleStillReceiving(sender),
                        onDeleteAccount: () => _handleDeleteAccount(sender),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        _StickySelectionBar(
          unsubscribeCount: _controller.unsubscribeCount,
          keepCount: _controller.keepCount,
          scheme: scheme,
          onClear: _controller.clearUnsubscribeSelections,
          onProceed: () => unawaited(_handleProceedUnsubscribe()),
        ),
      ],
    );
  }
}

class _ReviewEmptyState extends StatelessWidget {
  const _ReviewEmptyState({
    required this.scanIssue,
    required this.canScan,
    required this.onScan,
    required this.onOpenConnect,
  });

  final ReviewScanIssue scanIssue;
  final bool canScan;
  final Future<void> Function() onScan;
  final VoidCallback? onOpenConnect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final isNoResults = scanIssue == ReviewScanIssue.noResults;
    final IconData icon;
    final String heading;
    final String body;
    if (isNoResults) {
      icon = Icons.inbox_outlined;
      heading = l10n.reviewEmptyNoResultsTitle;
      body = l10n.reviewEmptyNoResultsBody;
    } else {
      icon = Icons.mark_email_read_outlined;
      heading = l10n.reviewPlaceholderTitle;
      body = l10n.reviewPlaceholderBody;
    }

    return Center(
      key: isNoResults ? const Key('review_empty_no_results') : null,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 48,
                color: scheme.primary,
                semanticLabel: heading,
              ),
              const SizedBox(height: 16),
              Text(
                heading,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              if (scanIssue != ReviewScanIssue.none &&
                  scanIssue != ReviewScanIssue.noResults) ...<Widget>[
                const SizedBox(height: 16),
                _ScanIssueNoticeCard(
                  scanIssue: scanIssue,
                  onOpenConnect: onOpenConnect,
                ),
              ],
              if (!canScan && scanIssue == ReviewScanIssue.none) ...<Widget>[
                const SizedBox(height: 14),
                Text(
                  l10n.reviewScanConnectPrompt,
                  key: const Key('review_scan_connect_prompt'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('review_scan_inbox_button'),
                onPressed: canScan ? () => unawaited(onScan()) : null,
                icon: const Icon(Icons.search_outlined),
                label: Text(
                  isNoResults
                      ? l10n.reviewRescanButton
                      : l10n.reviewScanInboxButton,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(180, 48),
                ),
              ),
              if (!canScan &&
                  onOpenConnect != null &&
                  scanIssue != ReviewScanIssue.authFailed &&
                  scanIssue != ReviewScanIssue.noCredentials) ...<Widget>[
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('review_connect_mailbox_button'),
                  onPressed: onOpenConnect,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(l10n.navConnectLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanIssueNoticeCard extends StatelessWidget {
  const _ScanIssueNoticeCard({
    required this.scanIssue,
    required this.onOpenConnect,
    this.onDismiss,
  });

  final ReviewScanIssue scanIssue;
  final VoidCallback? onOpenConnect;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    var cardKey = const Key('review_dashboard_issue_banner');
    var background = scheme.errorContainer;
    var foreground = scheme.onErrorContainer;
    var icon = Icons.error_outline;
    String? title;
    var body = l10n.reviewErrorScanFailedBody;
    var showReconnect = false;

    switch (scanIssue) {
      case ReviewScanIssue.offline:
        cardKey = const Key('review_error_offline');
        icon = Icons.wifi_off_outlined;
        title = l10n.reviewErrorOfflineTitle;
        body = l10n.reviewErrorOfflineBody;
      case ReviewScanIssue.authFailed:
        cardKey = const Key('review_error_auth_failed');
        icon = Icons.key_off_outlined;
        title = l10n.reviewErrorAuthFailedTitle;
        body = l10n.reviewErrorAuthFailedBody;
        showReconnect = onOpenConnect != null;
      case ReviewScanIssue.noCredentials:
        cardKey = const Key('review_error_no_credentials');
        icon = Icons.link_off_outlined;
        title = l10n.reviewErrorNoCredentialsTitle;
        body = l10n.reviewScanConnectPrompt;
        showReconnect = onOpenConnect != null;
      case ReviewScanIssue.loadFailed:
        cardKey = const Key('review_error_load_failed');
        title = l10n.reviewErrorLoadFailedTitle;
        body = l10n.reviewErrorLoadFailedBody;
      case ReviewScanIssue.cancelled:
        cardKey = const Key('review_scan_cancelled_notice');
        background = scheme.secondaryContainer;
        foreground = scheme.onSecondaryContainer;
        icon = Icons.info_outline;
        body = l10n.reviewScanCancelledNotice;
      case ReviewScanIssue.otherError:
        cardKey = const Key('review_error_generic');
        title = l10n.reviewErrorScanFailedTitle;
        body = l10n.reviewErrorScanFailedBody;
      case ReviewScanIssue.noResults:
        cardKey = const Key('review_empty_no_results');
        background = scheme.secondaryContainer;
        foreground = scheme.onSecondaryContainer;
        icon = Icons.inbox_outlined;
        title = l10n.reviewEmptyNoResultsTitle;
        body = l10n.reviewEmptyNoResultsBody;
      case ReviewScanIssue.none:
        return const SizedBox.shrink();
    }

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: cardKey,
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, color: foreground),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (title != null) ...<Widget>[
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        body,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    tooltip: l10n.reviewClearSearchLabel,
                    onPressed: onDismiss,
                    color: foreground,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(Icons.close, size: 18),
                  ),
              ],
            ),
            if (showReconnect) ...<Widget>[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                key: const Key('review_reconnect_button'),
                onPressed: onOpenConnect,
                icon: const Icon(Icons.lock_reset_outlined),
                label: Text(l10n.reviewReconnectButton),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashboardSummaryCards extends StatelessWidget {
  const _DashboardSummaryCards({
    required this.noiseScore,
    required this.noiseLevel,
    required this.sendersFound,
    required this.monthlyEmails,
  });

  final int noiseScore;
  final InboxNoiseLevel noiseLevel;
  final int sendersFound;
  final double monthlyEmails;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = noiseBadgeColors(scheme, noiseLevel);
    final levelText = localizedNoiseLevel(l10n, noiseLevel);

    final noiseTile = _MetricTile(
      label: l10n.reviewSummaryNoiseLabel,
      value: '$noiseScore',
      badge: levelText,
      badgeBackground: colors.background,
      badgeForeground: colors.foreground,
    );
    final sendersTile = _MetricTile(
      label: l10n.reviewSummarySendersLabel,
      value: sendersFound.toString(),
    );
    final monthlyTile = _MetricTile(
      label: l10n.reviewSummaryMonthlyLabel,
      value: formatMonthlyRate(monthlyEmails),
    );

    // Three tiles side by side are too narrow for large accessibility text
    // (words would break mid-word), so they stack.
    final largeText = MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.3;
    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          noiseTile,
          const SizedBox(height: 8),
          sendersTile,
          const SizedBox(height: 8),
          monthlyTile,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: noiseTile),
          const SizedBox(width: 8),
          Expanded(child: sendersTile),
          const SizedBox(width: 8),
          Expanded(child: monthlyTile),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.badge,
    this.badgeBackground,
    this.badgeForeground,
  });

  final String label;
  final String value;
  final String? badge;
  final Color? badgeBackground;
  final Color? badgeForeground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badgeSuffix = badge == null ? '' : ', $badge';
    final semanticText = '$label: $value$badgeSuffix';

    return Semantics(
      container: true,
      label: semanticText,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              // Value and level badge share a line; the badge wraps below
              // only when there is no room.
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    value,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBackground,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badge!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: badgeForeground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProminentEntryPointsRow extends StatelessWidget {
  const _ProminentEntryPointsRow({
    required this.onStillReceiving,
    required this.onDeleteAccount,
  });

  final VoidCallback onStillReceiving;
  final VoidCallback onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Phones get compact side-by-side cards so the sender list starts
        // sooner; wider screens keep the descriptive cards.
        final compact = constraints.maxWidth < 520;
        final stillCard = _QuickActionCard(
          buttonKey: const Key('review_still_receiving_button'),
          icon: Icons.notifications_active_outlined,
          title: l10n.reviewStillReceivingTitle,
          subtitle: l10n.reviewStillReceivingSubtitle,
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: scheme.onSecondaryContainer,
          onTap: onStillReceiving,
          compact: compact,
        );
        final deleteCard = _QuickActionCard(
          buttonKey: const Key('review_delete_account_button'),
          icon: Icons.person_remove_outlined,
          title: l10n.reviewDeleteAccountTitle,
          subtitle: l10n.reviewDeleteAccountSubtitle,
          backgroundColor: scheme.tertiaryContainer,
          foregroundColor: scheme.onTertiaryContainer,
          onTap: onDeleteAccount,
          compact: compact,
        );

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: stillCard),
              SizedBox(width: compact ? 8 : 10),
              Expanded(child: deleteCard),
            ],
          ),
        );
      },
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.buttonKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
    this.compact = false,
  });

  /// Phone layout: icon and title only, so both cards fit side by side.
  /// The subtitle stays in the screen-reader label.
  final bool compact;

  final Key buttonKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Semantics(
          button: true,
          label: '$title. $subtitle',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 14,
                vertical: compact ? 8 : 12,
              ),
              child: ExcludeSemantics(
                child: compact
                    ? Row(
                        children: <Widget>[
                          Icon(icon, color: foregroundColor, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: foregroundColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: <Widget>[
                          Icon(icon, color: foregroundColor),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  title,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: foregroundColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: foregroundColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: foregroundColor),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTabStrip extends StatelessWidget {
  const _CategoryTabStrip({
    required this.controller,
    required this.totalCount,
    required this.counts,
    required this.onTabTap,
  });

  final TabController controller;
  final int totalCount;
  final Map<SenderCategory, int> counts;
  final ValueChanged<int> onTabTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: TabBar(
        controller: controller,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        onTap: onTabTap,
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorSize: TabBarIndicatorSize.tab,
        tabs: <Widget>[
          Tab(
            key: const Key('category_tab_all'),
            height: 48,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(
                child: Text('${l10n.reviewCategoryAll} ($totalCount)'),
              ),
            ),
          ),
          for (final category in SenderCategory.values)
            _buildCategoryTab(l10n, category, counts[category] ?? 0),
        ],
      ),
    );
  }

  Tab _buildCategoryTab(
    AppLocalizations l10n,
    SenderCategory category,
    int count,
  ) {
    final label = localizedCategoryLabel(l10n, category);
    return Tab(
      key: Key('category_tab_${category.name}'),
      height: 48,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(child: Text('$label ($count)')),
      ),
    );
  }
}

class _SearchAndSortBar extends StatelessWidget {
  const _SearchAndSortBar({
    required this.searchController,
    required this.searchQuery,
    required this.sortOption,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onSortChanged,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final SenderSortOption sortOption;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<SenderSortOption> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final Widget? clearButton;
        if (searchQuery.isEmpty) {
          clearButton = null;
        } else {
          clearButton = IconButton(
            key: const Key('review_clear_search_button'),
            tooltip: l10n.reviewClearSearchLabel,
            constraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            onPressed: onClearSearch,
            icon: const Icon(Icons.clear),
          );
        }

        final searchField = TextField(
          key: const Key('review_search_field'),
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            labelText: l10n.reviewSearchLabel,
            hintText: l10n.reviewSearchHint,
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            suffixIcon: clearButton,
          ),
        );

        final sortField = Semantics(
          label: l10n.reviewSortLabel,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: l10n.reviewSortLabel,
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<SenderSortOption>(
                key: const Key('review_sort_dropdown'),
                value: sortOption,
                isExpanded: true,
                items: <DropdownMenuItem<SenderSortOption>>[
                  for (final option in SenderSortOption.values)
                    DropdownMenuItem<SenderSortOption>(
                      value: option,
                      child: Text(localizedSortOption(l10n, option)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    onSortChanged(value);
                  }
                },
              ),
            ),
          ),
        );

        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth >= 520) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 3, child: searchField),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: sortField),
            ],
          );
        }
        // Phones at normal text size: one row, so the sender list starts
        // sooner. Large accessibility text keeps the stacked layout.
        if (constraints.maxWidth >= 340 && textScale < 1.3) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: searchField),
              const SizedBox(width: 8),
              Expanded(child: sortField),
            ],
          );
        }

        return Column(
          children: <Widget>[
            searchField,
            const SizedBox(height: 10),
            sortField,
          ],
        );
      },
    );
  }
}

class _KeepFavoritesPromptCard extends StatelessWidget {
  const _KeepFavoritesPromptCard({
    required this.categoryLabel,
    required this.keptCount,
    required this.remainingCount,
    required this.onBulkSelectRest,
  });

  final String categoryLabel;
  final int keptCount;
  final int remainingCount;
  final VoidCallback onBulkSelectRest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final String helperBody;
    if (keptCount == 0) {
      helperBody = l10n.reviewKeepPromptBodyZero;
    } else if (keptCount <= 2) {
      helperBody = l10n.reviewKeepPromptBodySome(keptCount, remainingCount);
    } else {
      helperBody = l10n.reviewKeepPromptBodyMany(keptCount);
    }

    return Container(
      key: const Key('review_keep_prompt_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.reviewKeepPromptHeadline(categoryLabel),
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            helperBody,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            key: const Key('review_bulk_select_rest_button'),
            onPressed: remainingCount == 0 ? null : onBulkSelectRest,
            icon: const Icon(Icons.checklist_outlined),
            label: Text(l10n.reviewBulkSelectRestLabel(remainingCount)),
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilteredEmptyState extends StatelessWidget {
  const _FilteredEmptyState({required this.onClearFilters});

  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.filter_list_off, size: 36, color: scheme.primary),
          const SizedBox(height: 12),
          Text(
            l10n.reviewFilteredEmptyTitle,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            l10n.reviewFilteredEmptyBody,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            key: const Key('review_clear_filters_button'),
            onPressed: onClearFilters,
            style: OutlinedButton.styleFrom(minimumSize: const Size(140, 48)),
            child: Text(l10n.reviewClearFiltersButton),
          ),
        ],
      ),
    );
  }
}

class _SenderDashboardCard extends StatelessWidget {
  const _SenderDashboardCard({
    required this.sender,
    required this.selection,
    required this.onToggleKeep,
    required this.onToggleUnsubscribe,
    required this.onEditCategory,
    required this.onStillReceiving,
    required this.onDeleteAccount,
    super.key,
  });

  final SenderAnalysis sender;
  final SenderSelectionState selection;
  final VoidCallback onToggleKeep;
  final VoidCallback onToggleUnsubscribe;
  final VoidCallback onEditCategory;
  final VoidCallback onStillReceiving;
  final VoidCallback onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = senderDisplayTitle(sender);
    final subtitle = senderSubtitle(sender);
    final volumeText = l10n.reviewSenderVolume(sender.messageCount);
    final rateText = l10n.reviewSenderFrequency(
      formatMonthlyRate(sender.emailsPerMonth),
    );
    final lastSeenText = l10n.reviewSenderLastSeen(
      formatShortDate(sender.lastSeen),
    );
    final unsubText = localizedUnsubscribeLabel(
      l10n,
      sender.unsubscribeMethod,
    );
    final categoryText = localizedCategoryLabel(
      l10n,
      sender.effectiveCategory,
    );

    final isKept = selection == SenderSelectionState.keep;
    final isUnsubscribe = selection == SenderSelectionState.unsubscribe;

    final editLabel = '${l10n.reviewEditCategoryTitle}: $title, $categoryText';
    final IconData unsubIcon;
    if (isUnsubscribe) {
      unsubIcon = Icons.unsubscribe;
    } else {
      unsubIcon = Icons.unsubscribe_outlined;
    }
    final Color borderColor;
    if (isKept) {
      borderColor = scheme.primary;
    } else if (isUnsubscribe) {
      borderColor = scheme.error;
    } else {
      borderColor = scheme.outlineVariant;
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: borderColor,
          width: isKept || isUnsubscribe ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _MetaBadge(text: volumeText, scheme: scheme),
                _MetaBadge(text: rateText, scheme: scheme),
                _MetaBadge(text: lastSeenText, scheme: scheme),
                _MetaBadge(text: unsubText, scheme: scheme),
                if (sender.unsubscribeRecord.status != UnsubscribeStatus.none)
                  _MetaBadge(
                    key: Key('sender_unsub_status_${sender.senderKey}'),
                    text: unsubscribeStatusWithDate(
                      l10n,
                      sender.unsubscribeRecord,
                    ),
                    scheme: scheme,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Semantics(
                  button: true,
                  label: editLabel,
                  child: OutlinedButton.icon(
                    key: Key('sender_category_btn_${sender.senderKey}'),
                    onPressed: onEditCategory,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(categoryText),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  toggled: isKept,
                  label: '${l10n.reviewKeepButtonLabel} $title',
                  child: _DispositionButton(
                    buttonKey: Key('sender_keep_btn_${sender.senderKey}'),
                    selected: isKept,
                    icon: isKept ? Icons.star : Icons.star_outline,
                    label: l10n.reviewKeepButtonLabel,
                    selectedBackground: scheme.primaryContainer,
                    selectedForeground: scheme.onPrimaryContainer,
                    onTap: onToggleKeep,
                  ),
                ),
                Semantics(
                  button: true,
                  toggled: isUnsubscribe,
                  label: '${l10n.reviewUnsubscribeButtonLabel} $title',
                  child: _DispositionButton(
                    buttonKey: Key('sender_unsub_btn_${sender.senderKey}'),
                    selected: isUnsubscribe,
                    icon: unsubIcon,
                    label: l10n.reviewUnsubscribeButtonLabel,
                    selectedBackground: scheme.errorContainer,
                    selectedForeground: scheme.onErrorContainer,
                    onTap: onToggleUnsubscribe,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                Semantics(
                  button: true,
                  label: '${l10n.reviewSenderStillReceivingLabel} $title',
                  child: FilledButton.tonalIcon(
                    key: Key('sender_still_receiving_btn_${sender.senderKey}'),
                    onPressed: onStillReceiving,
                    icon: const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                    ),
                    label: Text(l10n.reviewSenderStillReceivingLabel),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: '${l10n.reviewDeleteSenderTooltip} $title',
                  child: FilledButton.tonalIcon(
                    key: Key('sender_delete_btn_${sender.senderKey}'),
                    onPressed: onDeleteAccount,
                    icon: const Icon(Icons.person_remove_outlined, size: 18),
                    label: Text(l10n.reviewDeleteSenderTooltip),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({
    required this.text,
    required this.scheme,
    super.key,
  });

  final String text;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final labelMedium = Theme.of(context).textTheme.labelMedium;
    final textStyle = labelMedium?.copyWith(color: scheme.onSurface);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: textStyle),
    );
  }
}

class _DispositionButton extends StatelessWidget {
  const _DispositionButton({
    required this.buttonKey,
    required this.selected,
    required this.icon,
    required this.label,
    required this.selectedBackground,
    required this.selectedForeground,
    required this.onTap,
  });

  final Key buttonKey;
  final bool selected;
  final IconData icon;
  final String label;
  final Color selectedBackground;
  final Color selectedForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected ? selectedBackground : scheme.surface;
    final foreground = selected ? selectedForeground : scheme.onSurface;
    final border = selected ? selectedForeground : scheme.outline;

    return OutlinedButton.icon(
      key: buttonKey,
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: background,
        foregroundColor: foreground,
        side: BorderSide(color: border),
      ),
    );
  }
}

class _StickySelectionBar extends StatelessWidget {
  const _StickySelectionBar({
    required this.unsubscribeCount,
    required this.keepCount,
    required this.scheme,
    required this.onClear,
    required this.onProceed,
  });

  final int unsubscribeCount;
  final int keepCount;
  final ColorScheme scheme;
  final VoidCallback onClear;
  final VoidCallback onProceed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final selectedText = l10n.reviewStickySelectedCount(unsubscribeCount);
    final keptText = l10n.reviewStickyKeptCount(keepCount);

    final counts = Semantics(
      liveRegion: true,
      container: true,
      label: '$selectedText, $keptText',
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              selectedText,
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              keptText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    final buttons = <Widget>[
      if (unsubscribeCount > 0)
        TextButton(
          key: const Key('review_sticky_clear_button'),
          onPressed: onClear,
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: Text(l10n.reviewStickyClearLabel),
        ),
      FilledButton(
        key: const Key('review_sticky_proceed_button'),
        onPressed: unsubscribeCount == 0 ? null : onProceed,
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        child: Text(l10n.reviewStickyProceedLabel(unsubscribeCount)),
      ),
    ];

    // With large accessibility text the counts and the buttons no longer fit
    // on one line, so they stack.
    final stacked = MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.3;

    return Material(
      key: const Key('review_sticky_action_bar'),
      elevation: 4,
      color: scheme.surfaceContainerLow,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: stacked
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    counts,
                    const SizedBox(height: 8),
                    // Buttons move onto their own lines rather than overflow.
                    OverflowBar(
                      spacing: 8,
                      overflowSpacing: 4,
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      children: buttons,
                    ),
                  ],
                )
              // One line when it fits; otherwise the buttons move below
              // the counts (for example: three selected on a narrow phone).
              : OverflowBar(
                  spacing: 8,
                  overflowSpacing: 8,
                  alignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    counts,
                    // A Wrap never overflows, even when text measurement
                    // rounds a pixel wider than the bar decided.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.end,
                      children: buttons,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Results are kept for this session only (the device cannot protect them on
/// disk, for example because no passcode is set).
class _MemoryOnlyNotice extends StatelessWidget {
  const _MemoryOnlyNotice();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        key: const Key('review_memory_only_notice'),
        color: scheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.lock_clock_outlined,
                color: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.reviewMemoryOnlyNotice,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
