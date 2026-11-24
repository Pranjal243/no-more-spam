import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/inbox_analysis_engine.dart';
import '../../analysis/sender_category.dart';
import '../../core/models/message_header.dart';
import '../../core/models/provider_credentials.dart';
import '../../core/models/unsubscribe_method.dart';
import '../../data/local_sync_state_store.dart';
import '../../data/secure_credential_store.dart';
import '../../data/sync_state_repository.dart';
import '../../providers/imap/imap_config.dart';
import '../../providers/imap/imap_reader_service.dart';
import '../../providers/provider_preset.dart';

typedef _DebugStores = ({
  SenderAggregateStore? aggStore,
  SyncStateRepository? syncRepo,
});

/// Temporary debug-only inspector for running local sync and viewing aggregate
/// analysis metrics without displaying or persisting subjects or bodies.
///
/// Renders nothing outside debug builds (`kDebugMode == false`).
class DebugAnalysisScreen extends StatefulWidget {
  /// Creates a [DebugAnalysisScreen].
  const DebugAnalysisScreen({
    this.aggregateStore,
    this.syncStateRepository,
    this.credentialStore,
    this.analysisEngine = const InboxAnalysisEngine(),
    this.activeProviderId,
    this.scanMailbox,
    this.clientFactory,
    super.key,
  });

  /// Optional per-sender aggregate store override.
  final SenderAggregateStore? aggregateStore;

  /// Optional sync checkpoint repository override.
  final SyncStateRepository? syncStateRepository;

  /// Optional credential store override for real debug IMAP syncs.
  final CredentialStore? credentialStore;

  /// On-device analysis engine running header grouping and scoring.
  final InboxAnalysisEngine analysisEngine;

  /// Connected provider identifier from the active onboarding session, if any.
  final String? activeProviderId;

  /// Optional local header fetch callback (replaces default IMAP sync).
  final Future<List<MessageHeader>> Function()? scanMailbox;

  /// Optional IMAP client factory override for testability.
  final ImapClientFactory? clientFactory;

  @override
  State<DebugAnalysisScreen> createState() => _DebugAnalysisScreenState();
}

class _DebugAnalysisScreenState extends State<DebugAnalysisScreen> {
  InboxAnalysisResult? _result;
  bool _isScanning = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      unawaited(_loadPersistedAggregates());
    }
  }

  Future<_DebugStores> _resolveStores() async {
    var aggStore = widget.aggregateStore;
    var syncRepo = widget.syncStateRepository;

    if (aggStore is FileLocalDataStore && syncRepo == null) {
      syncRepo = aggStore;
    }

    if (aggStore == null || syncRepo == null) {
      try {
        final dir = await getApplicationSupportDirectory();
        final localStore = FileLocalDataStore(dir);
        aggStore ??= localStore;
        syncRepo ??= localStore;
      } on Object catch (_) {
        // Fallback when platform support directory is unavailable in tests.
      }
    }

    return (aggStore: aggStore, syncRepo: syncRepo);
  }

  Future<void> _loadPersistedAggregates() async {
    final stores = await _resolveStores();
    final aggStore = stores.aggStore;
    if (aggStore == null) {
      return;
    }
    try {
      final saved = await aggStore.loadAll();
      if (!mounted || saved.isEmpty) {
        return;
      }
      final loadedResult = InboxAnalysisEngine.resultFromAggregates(saved);
      setState(() {
        _result = loadedResult;
      });
    } on Object catch (_) {
      // Ignore corrupt or missing local debug state on startup.
    }
  }

  Future<void> _runScan() async {
    if (!kDebugMode || _isScanning) {
      return;
    }

    setState(() {
      _isScanning = true;
      _statusMessage = null;
    });

    try {
      final stores = await _resolveStores();
      final aggStore = stores.aggStore;
      final List<MessageHeader> headers;

      if (widget.scanMailbox != null) {
        headers = await widget.scanMailbox!();
      } else {
        final fetched = await _fetchHeadersFromConnectedMailbox(
          aggStore: aggStore,
          syncRepo: stores.syncRepo,
        );
        if (fetched == null) {
          if (!mounted) {
            return;
          }
          setState(() {
            _isScanning = false;
            _statusMessage =
                'No connected mailbox found. Connect an account first.';
          });
          return;
        }
        headers = fetched;
      }

      final InboxAnalysisResult computed;
      if (headers.isEmpty && aggStore != null) {
        final saved = await aggStore.loadAll();
        computed = InboxAnalysisEngine.resultFromAggregates(saved);
      } else if (aggStore != null) {
        computed = await widget.analysisEngine.analyzeAndPersist(
          headers,
          aggregateStore: aggStore,
        );
      } else {
        computed = await widget.analysisEngine.analyze(headers);
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _result = computed;
        _isScanning = false;
        if (computed.aggregates.isEmpty) {
          _statusMessage = 'Scan finished with 0 message headers.';
        }
      });
    } on Object catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isScanning = false;
        _statusMessage = 'Local debug scan failed. Check connection setup.';
      });
    }
  }

  Future<List<MessageHeader>?> _fetchHeadersFromConnectedMailbox({
    required SenderAggregateStore? aggStore,
    required SyncStateRepository? syncRepo,
  }) async {
    final credStore = widget.credentialStore ?? SecureCredentialStore();
    final candidateIds = <String>[
      if (widget.activeProviderId != null) widget.activeProviderId!,
      for (final preset in ProviderPreset.builtIn) preset.providerId,
      'custom_imap',
    ];

    String? matchedProviderId;
    ProviderCredentials? credentials;
    for (final providerId in candidateIds) {
      final found = await credStore.read(providerId);
      if (found != null) {
        matchedProviderId = providerId;
        credentials = found;
        break;
      }
    }

    if (matchedProviderId == null || credentials == null) {
      return null;
    }

    final host = _resolveHost(matchedProviderId, credentials);
    if (host == null || host.isEmpty) {
      return null;
    }

    final config = ImapConfig(
      host: host,
      port: credentials.port,
      email: credentials.email,
      appPassword: credentials.secret,
      providerId: matchedProviderId,
    );
    final imapService = ImapReaderService(
      config: config,
      credentialStore: credStore,
      syncStateRepository: syncRepo,
      aggregateStore: aggStore,
      clientFactory: widget.clientFactory,
    );
    final syncResult = await imapService.listMessageHeaders();
    return syncResult.headers;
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

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    final result = _result;
    final aggregates = result?.aggregates ?? const <SenderAggregate>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Debug Scan Inspector')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildHeaderCard(context),
              if (_statusMessage != null) _buildStatusBanner(context),
              if (result != null) _buildNoiseCard(context, result),
              Expanded(
                child: aggregates.isEmpty
                    ? _buildEmptyState(context)
                    : ListView.separated(
                        itemCount: aggregates.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          return _buildAggregateTile(
                            aggregates[index],
                            index,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final buttonIcon = _isScanning
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.radar);

    return Card(
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Debug-only local analysis inspector. Subjects and message '
              'bodies are never stored or displayed.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('debug_scan_button'),
              onPressed: _isScanning ? null : _runScan,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              icon: buttonIcon,
              label: Text(_isScanning ? 'Scanning…' : 'Scan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        color: scheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _statusMessage ?? '',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoiseCard(BuildContext context, InboxAnalysisResult result) {
    final theme = Theme.of(context);
    final levelLabel = _noiseLevelLabel(result.noiseLevel);
    final count = result.aggregates.length;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Card(
        key: const Key('debug_noise_score'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Noise Score: ${result.noiseScore}/100',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$levelLabel • $count senders • '
                      '${result.totalMessages} msgs',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Chip(label: Text(levelLabel)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Text(
        'Tap Scan to sync headers locally and inspect per-sender aggregates.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }

  Widget _buildAggregateTile(SenderAggregate agg, int index) {
    final rawDomain = agg.senderDomain;
    final domain = (rawDomain != null && rawDomain.isNotEmpty)
        ? rawDomain
        : '(unknown domain)';
    final rate = agg.emailsPerMonth.toStringAsFixed(1);
    final category = _categoryLabel(agg.effectiveCategory);
    final unsub = _unsubscribeLabel(agg.unsubscribeMethod);

    return Card(
      key: ValueKey<String>(agg.senderKey ?? '$domain#$index'),
      child: ListTile(
        title: Text(domain),
        subtitle: Text(
          '${agg.messageCount} msgs • $rate/mo • $category • $unsub',
        ),
      ),
    );
  }

  static String _noiseLevelLabel(InboxNoiseLevel level) {
    return switch (level) {
      InboxNoiseLevel.calm => 'Calm',
      InboxNoiseLevel.moderate => 'Moderate',
      InboxNoiseLevel.noisy => 'Noisy',
      InboxNoiseLevel.overwhelming => 'Overwhelming',
    };
  }

  static String _categoryLabel(SenderCategory category) {
    return switch (category) {
      SenderCategory.newsletters => 'Newsletters',
      SenderCategory.promotions => 'Promotions',
      SenderCategory.social => 'Social',
      SenderCategory.jobAlerts => 'Job alerts',
      SenderCategory.finance => 'Finance',
      SenderCategory.travel => 'Travel',
      SenderCategory.productUpdates => 'Product updates',
      SenderCategory.forums => 'Forums',
      SenderCategory.other => 'Other',
    };
  }

  static String _unsubscribeLabel(UnsubscribeMethod method) {
    return switch (method) {
      UnsubscribeMethod.oneClick => 'one-click',
      UnsubscribeMethod.https => 'https',
      UnsubscribeMethod.mailto => 'mailto',
      UnsubscribeMethod.none => 'none',
    };
  }
}
