import 'dart:isolate';
import 'dart:math' as math;

import '../core/models/message_header.dart';
import '../core/models/unsubscribe_method.dart';
import '../core/models/unsubscribe_record.dart';
import '../data/local_sync_state_store.dart';
import 'analysis_models.dart';
import 'header_parsing.dart';
import 'on_device_ai_adapter.dart';
import 'rule_based_header_analyzer.dart';
import 'sender_category.dart';

/// Local analysis coordinator executing header grouping, unsubscribe parsing,
/// deterministic categorization, and Noise Score calculation on-device.
///
/// Heavy processing runs inside a Dart isolate by default ([useIsolate]) with
/// zero network calls and zero cloud AI dependencies.
final class InboxAnalysisEngine {
  /// Creates an [InboxAnalysisEngine].
  const InboxAnalysisEngine({
    this.analyzer = const RuleBasedHeaderAnalyzer(),
    this.onDeviceAiAdapter = const DisabledOnDeviceAiAdapter(),
    this.enableOnDeviceAi = false,
    this.useIsolate = true,
  });

  /// Maximum number of senders in [InboxAnalysisResult.topNoisiestSenders].
  static const int maxTopNoisiestSenders = 10;

  /// Deterministic rule-based classifier executed inside the worker isolate.
  final RuleBasedHeaderAnalyzer analyzer;

  /// Optional device-local AI adapter (off by default).
  final OnDeviceAiAdapter onDeviceAiAdapter;

  /// Explicit opt-in flag required before consulting [onDeviceAiAdapter].
  final bool enableOnDeviceAi;

  /// Whether to offload grouping and rule scoring into `Isolate.run`.
  final bool useIsolate;

  /// Analyzes [headers] locally and computes sender summaries and Noise Score.
  ///
  /// Any [categoryOverrides] keyed by `senderKey`, `domain:<domain>`, or
  /// normalized email address replace the heuristic classification while
  /// keeping [SenderAnalysis.detectedCategory] intact.
  Future<InboxAnalysisResult> analyze(
    List<MessageHeader> headers, {
    Map<String, SenderCategory> categoryOverrides =
        const <String, SenderCategory>{},
    DateTime? referenceNow,
  }) async {
    final immutableHeaders = List<MessageHeader>.unmodifiable(headers);
    final normalizedOverrides = Map<String, SenderCategory>.unmodifiable(
      <String, SenderCategory>{
        for (final entry in categoryOverrides.entries)
          entry.key.trim().toLowerCase(): entry.value,
      },
    );
    final analyzedAt = (referenceNow ?? DateTime.now()).toUtc();
    final localAnalyzer = analyzer;

    InboxAnalysisResult result;
    if (useIsolate) {
      result = await Isolate.run(
        () => _analyzeHeaders(
          headers: immutableHeaders,
          analyzer: localAnalyzer,
          overrides: normalizedOverrides,
          analyzedAt: analyzedAt,
          ranInIsolate: true,
        ),
      );
    } else {
      result = _analyzeHeaders(
        headers: immutableHeaders,
        analyzer: localAnalyzer,
        overrides: normalizedOverrides,
        analyzedAt: analyzedAt,
        ranInIsolate: false,
      );
    }

    if (enableOnDeviceAi &&
        onDeviceAiAdapter.isSupported &&
        onDeviceAiAdapter.isEnabled &&
        result.senders.isNotEmpty) {
      result = await _applyOnDeviceAiRefinement(result);
    }

    return result;
  }

  /// Analyzes [headers] and saves sender aggregates via [aggregateStore].
  ///
  /// Previously saved [SenderAggregate.userCategoryOverride] values are
  /// preserved unless explicitly replaced via [categoryOverrides]. Subjects and
  /// message bodies are never persisted.
  ///
  /// With [mergeWithExisting] (incremental sync), [headers] are only the
  /// messages that arrived since the last checkpoint, so their aggregates are
  /// merged into the saved ones via [mergeAggregates] instead of replacing
  /// them. Without it (full scan), the saved aggregates are replaced.
  Future<InboxAnalysisResult> analyzeAndPersist(
    List<MessageHeader> headers, {
    required SenderAggregateStore aggregateStore,
    Map<String, SenderCategory> categoryOverrides =
        const <String, SenderCategory>{},
    DateTime? referenceNow,
    bool mergeWithExisting = false,
  }) async {
    final existing = await aggregateStore.loadAll();
    final mergedOverrides = <String, SenderCategory>{};

    for (final aggregate in existing) {
      final override = aggregate.userCategoryOverride;
      if (override == null) {
        continue;
      }
      final key = aggregate.senderKey?.trim().toLowerCase();
      if (key != null && key.isNotEmpty) {
        mergedOverrides[key] = override;
      }
      final addr = aggregate.senderAddress.trim().toLowerCase();
      if (addr.isNotEmpty) {
        mergedOverrides[addr] = override;
      }
    }

    for (final entry in categoryOverrides.entries) {
      mergedOverrides[entry.key.trim().toLowerCase()] = entry.value;
    }

    final result = await analyze(
      headers,
      categoryOverrides: mergedOverrides,
      referenceNow: referenceNow,
    );
    if (mergeWithExisting && existing.isNotEmpty) {
      final merged = resultFromAggregates(
        mergeAggregates(existing, result.aggregates),
        analyzedAt: result.analyzedAt,
      );
      await aggregateStore.saveAll(merged.aggregates);
      return merged;
    }
    final carried = withUnsubscribeRecords(result, <String, UnsubscribeRecord>{
      for (final aggregate in existing)
        if (aggregate.unsubscribe.status != UnsubscribeStatus.none)
          (aggregate.senderKey ?? aggregate.senderAddress).trim().toLowerCase():
              aggregate.unsubscribe,
    });
    final withGuides = withDeletionGuideOpened(carried, <String, DateTime>{
      for (final aggregate in existing)
        if (aggregate.deletionGuideOpenedAt case final openedAt?)
          (aggregate.senderKey ?? aggregate.senderAddress).trim().toLowerCase():
              openedAt,
    });
    await aggregateStore.saveAll(withGuides.aggregates);
    return withGuides;
  }

  /// Merges [fresh] aggregates (from newly synced headers only) into
  /// [existing] saved aggregates, matching senders by `senderKey` (or address).
  ///
  /// For a sender present in both: message counts add up, the first/last seen
  /// window widens, the monthly rate is recomputed over the combined window
  /// with the same formula as a full scan, the newest unsubscribe details win,
  /// the classification with the higher confidence is kept, and a user
  /// category override is never lost. Senders only in one list pass through.
  static List<SenderAggregate> mergeAggregates(
    List<SenderAggregate> existing,
    List<SenderAggregate> fresh,
  ) {
    String keyOf(SenderAggregate a) =>
        (a.senderKey ?? a.senderAddress).trim().toLowerCase();

    final merged = <String, SenderAggregate>{
      for (final aggregate in existing) keyOf(aggregate): aggregate,
    };
    for (final incoming in fresh) {
      final key = keyOf(incoming);
      final previous = merged[key];
      if (previous == null) {
        merged[key] = incoming;
        continue;
      }
      final count = previous.messageCount + incoming.messageCount;
      final firstCandidates = <DateTime>[
        previous.firstReceivedAt ?? previous.lastReceivedAt,
        incoming.firstReceivedAt ?? incoming.lastReceivedAt,
      ]..sort();
      final first = firstCandidates.first.toUtc();
      final last = (incoming.lastReceivedAt.isAfter(previous.lastReceivedAt)
              ? incoming.lastReceivedAt
              : previous.lastReceivedAt)
          .toUtc();
      final newer = incoming.lastReceivedAt.isAfter(previous.lastReceivedAt)
          ? incoming
          : previous;
      final unsubSource =
          newer.unsubscribeMethod != UnsubscribeMethod.none ? newer : previous;
      final unsubFallback =
          identical(unsubSource, previous) ? incoming : previous;
      final useIncomingCategory =
          incoming.categoryConfidence >= previous.categoryConfidence;

      merged[key] = SenderAggregate(
        senderAddress: newer.senderAddress,
        displayName: newer.displayName ?? previous.displayName,
        senderKey: previous.senderKey ?? incoming.senderKey,
        senderDomain: previous.senderDomain ?? incoming.senderDomain,
        listId: previous.listId ?? incoming.listId,
        messageCount: count,
        firstReceivedAt: first,
        lastReceivedAt: last,
        emailsPerMonth: monthlyRate(
          messageCount: count,
          firstSeen: first,
          lastSeen: last,
        ),
        hasListUnsubscribe:
            previous.hasListUnsubscribe || incoming.hasListUnsubscribe,
        hasOneClickUnsubscribe: unsubSource.hasOneClickUnsubscribe,
        unsubscribeMethod: unsubSource.unsubscribeMethod,
        unsubscribeHost:
            unsubSource.unsubscribeHost ?? unsubFallback.unsubscribeHost,
        category: useIncomingCategory ? incoming.category : previous.category,
        categoryConfidence: useIncomingCategory
            ? incoming.categoryConfidence
            : previous.categoryConfidence,
        userCategoryOverride:
            previous.userCategoryOverride ?? incoming.userCategoryOverride,
        unsubscribe: (previous.unsubscribe.status != UnsubscribeStatus.none
                ? previous.unsubscribe
                : incoming.unsubscribe)
            .withMailReceivedAt(last),
        deletionGuideOpenedAt:
            previous.deletionGuideOpenedAt ?? incoming.deletionGuideOpenedAt,
      );
    }
    return merged.values.toList(growable: false);
  }

  /// Estimated emails per month: [messageCount] spread over the
  /// [firstSeen]..[lastSeen] window, never shorter than 30 days, rounded to
  /// two decimals. Shared by full scans and incremental merges.
  static double monthlyRate({
    required int messageCount,
    required DateTime firstSeen,
    required DateTime lastSeen,
  }) {
    final spanDays =
        lastSeen.difference(firstSeen).inSeconds / Duration.secondsPerDay;
    final effectiveSpanDays = math.max(30.0, spanDays);
    final rawRate = messageCount / (effectiveSpanDays / 30.0);
    return (rawRate * 100).round() / 100.0;
  }

  /// Updates or clears a local user category override in [aggregateStore].
  Future<SenderAggregate?> updateCategoryOverride({
    required SenderAggregateStore aggregateStore,
    required String senderKeyOrAddress,
    SenderCategory? category,
  }) async {
    final target = senderKeyOrAddress.trim().toLowerCase();
    if (target.isEmpty) {
      return null;
    }

    final existing = await aggregateStore.loadAll();
    SenderAggregate? updatedTarget;
    final updatedList = <SenderAggregate>[];

    for (final aggregate in existing) {
      final matchesKey = aggregate.senderKey?.trim().toLowerCase() == target;
      final matchesAddress =
          aggregate.senderAddress.trim().toLowerCase() == target;
      if (matchesKey || matchesAddress) {
        final updated = aggregate.copyWith(
          userCategoryOverride: category,
          clearUserCategoryOverride: category == null,
        );
        updatedTarget ??= updated;
        updatedList.add(updated);
      } else {
        updatedList.add(aggregate);
      }
    }

    if (updatedTarget != null) {
      await aggregateStore.saveAll(updatedList);
    }
    return updatedTarget;
  }

  /// Reconstructs an [InboxAnalysisResult] from persisted [aggregates].
  static InboxAnalysisResult resultFromAggregates(
    List<SenderAggregate> aggregates, {
    DateTime? analyzedAt,
  }) {
    final resolvedAt = (analyzedAt ?? DateTime.now()).toUtc();
    if (aggregates.isEmpty) {
      return InboxAnalysisResult(
        totalMessages: 0,
        senders: const <SenderAnalysis>[],
        topNoisiestSenders: const <SenderAnalysis>[],
        noiseScore: 0,
        noiseLevel: InboxNoiseLevel.calm,
        aggregates: const <SenderAggregate>[],
        ranInIsolate: false,
        analyzedAt: resolvedAt,
      );
    }

    var totalMessages = 0;
    final senderAnalyses = <SenderAnalysis>[];
    for (final aggregate in aggregates) {
      totalMessages += aggregate.messageCount;
      final parsedIdentity = parseSenderIdentity(
        aggregate.senderAddress,
        aggregate.displayName,
      );
      final domain = aggregate.senderDomain ?? parsedIdentity.domain;
      final listId = normalizeListId(aggregate.listId);
      final key = aggregate.senderKey ??
          groupKeyFor(
            domain: domain,
            listId: listId,
            address: parsedIdentity.address,
          );
      final isOneClick = aggregate.hasOneClickUnsubscribe ||
          aggregate.unsubscribeMethod == UnsubscribeMethod.oneClick;
      // Only the method and host are stored; full targets are fetched fresh
      // from the mailbox when the user unsubscribes.
      final unsubInfo = ParsedUnsubscribe(
        bestMethod: aggregate.unsubscribeMethod,
        hasOneClickPost: isOneClick,
        knownHost: aggregate.unsubscribeHost,
      );

      final lastSeen = aggregate.lastReceivedAt.toUtc();
      final firstSeen = (aggregate.firstReceivedAt ?? lastSeen).toUtc();

      senderAnalyses.add(
        SenderAnalysis(
          senderKey: key,
          primaryAddress: parsedIdentity.address,
          senderDomain: domain,
          listId: listId,
          displayName: parsedIdentity.displayName ?? aggregate.displayName,
          messageCount: aggregate.messageCount,
          firstSeen: firstSeen,
          lastSeen: lastSeen,
          emailsPerMonth: aggregate.emailsPerMonth,
          unsubscribeInfo: unsubInfo,
          detectedCategory: aggregate.category,
          confidence: aggregate.categoryConfidence,
          userCategoryOverride: aggregate.userCategoryOverride,
          unsubscribeRecord: aggregate.unsubscribe,
          deletionGuideOpenedAt: aggregate.deletionGuideOpenedAt,
          noiseContribution: 0,
        ),
      );
    }

    return _finalizeResult(
      totalMessages: totalMessages,
      senders: senderAnalyses,
      ranInIsolate: false,
      analyzedAt: resolvedAt,
    );
  }

  /// Applies unsubscribe [records] (keyed by lower-cased sender key) to
  /// [current] and flags senders whose mail arrived after the request as
  /// [UnsubscribeStatus.stillReceiving].
  static InboxAnalysisResult withUnsubscribeRecords(
    InboxAnalysisResult current,
    Map<String, UnsubscribeRecord> records,
  ) {
    if (records.isEmpty) {
      return current;
    }
    final updatedSenders = <SenderAnalysis>[
      for (final sender in current.senders)
        if (records[sender.senderKey.toLowerCase()] case final record?)
          sender.copyWith(
            unsubscribeRecord: record.withMailReceivedAt(sender.lastSeen),
          )
        else
          sender,
    ];
    return _finalizeResult(
      totalMessages: current.totalMessages,
      senders: updatedSenders,
      ranInIsolate: current.ranInIsolate,
      analyzedAt: current.analyzedAt,
    );
  }

  /// Applies "deletion guide opened" times (keyed by lower-cased sender key)
  /// to [current].
  static InboxAnalysisResult withDeletionGuideOpened(
    InboxAnalysisResult current,
    Map<String, DateTime> openedAt,
  ) {
    if (openedAt.isEmpty) {
      return current;
    }
    final updatedSenders = <SenderAnalysis>[
      for (final sender in current.senders)
        if (openedAt[sender.senderKey.toLowerCase()] case final at?)
          sender.copyWith(deletionGuideOpenedAt: at)
        else
          sender,
    ];
    return _finalizeResult(
      totalMessages: current.totalMessages,
      senders: updatedSenders,
      ranInIsolate: current.ranInIsolate,
      analyzedAt: current.analyzedAt,
    );
  }

  /// Returns an updated [InboxAnalysisResult] with a local category override
  /// applied to [senderKey] (or cleared when [category] is `null`).
  static InboxAnalysisResult withCategoryOverride(
    InboxAnalysisResult current, {
    required String senderKey,
    SenderCategory? category,
  }) {
    final target = senderKey.trim().toLowerCase();
    final updatedSenders = <SenderAnalysis>[
      for (final sender in current.senders)
        if (sender.senderKey.toLowerCase() == target)
          sender.copyWith(
            userCategoryOverride: category,
            clearUserCategoryOverride: category == null,
          )
        else
          sender,
    ];
    return _finalizeResult(
      totalMessages: current.totalMessages,
      senders: updatedSenders,
      ranInIsolate: current.ranInIsolate,
      analyzedAt: current.analyzedAt,
    );
  }

  Future<InboxAnalysisResult> _applyOnDeviceAiRefinement(
    InboxAnalysisResult baseline,
  ) async {
    final refinedSenders = <SenderAnalysis>[];
    var changed = false;

    for (final sender in baseline.senders) {
      if (sender.isUserOverridden) {
        refinedSenders.add(sender);
        continue;
      }

      SenderClassification? refined;
      try {
        refined = await onDeviceAiAdapter.refineClassification(
          OnDeviceAiClassificationInput(
            senderDomain: sender.senderDomain,
            listId: sender.listId,
            heuristic: SenderClassification(
              category: sender.detectedCategory,
              confidence: sender.confidence,
              matchedSignals: sender.matchedSignals,
            ),
            messageCount: sender.messageCount,
          ),
        );
      } on Object {
        refined = null;
      }

      if (refined == null) {
        refinedSenders.add(sender);
      } else {
        changed = true;
        final signalSet = <String>{
          ...sender.matchedSignals,
          ...refined.matchedSignals,
          'adapter:on_device_ai',
        };
        final updatedSignals = signalSet.toList()..sort();
        refinedSenders.add(
          sender.copyWith(
            detectedCategory: refined.category,
            confidence: refined.confidence.clamp(0.0, 1.0).toDouble(),
            matchedSignals: List<String>.unmodifiable(updatedSignals),
          ),
        );
      }
    }

    if (!changed) {
      return baseline;
    }

    return _finalizeResult(
      totalMessages: baseline.totalMessages,
      senders: refinedSenders,
      ranInIsolate: baseline.ranInIsolate,
      analyzedAt: baseline.analyzedAt,
    );
  }
}

final class _SenderGroupAccumulator {
  _SenderGroupAccumulator({
    required this.senderKey,
    required this.senderDomain,
    required this.listId,
  });

  final String senderKey;
  final String senderDomain;
  final String? listId;
  final List<MessageHeader> headers = <MessageHeader>[];
  final List<ParsedUnsubscribe> unsubscribeEntries = <ParsedUnsubscribe>[];
  final Set<String> observedAddresses = <String>{};

  DateTime? firstSeen;
  DateTime? lastSeen;
  String? latestAddress;
  DateTime? latestAddressDate;
  String? latestDisplayName;
  DateTime? latestDisplayNameDate;
  bool hasBulkPrecedence = false;

  void add(
    MessageHeader header,
    SenderIdentity identity,
    ParsedUnsubscribe unsubscribe,
  ) {
    headers.add(header);
    unsubscribeEntries.add(unsubscribe);
    if (identity.address.isNotEmpty) {
      observedAddresses.add(identity.address);
    }

    final utcDate = header.date.toUtc();
    if (firstSeen == null || utcDate.isBefore(firstSeen!)) {
      firstSeen = utcDate;
    }
    if (lastSeen == null || utcDate.isAfter(lastSeen!)) {
      lastSeen = utcDate;
    }

    if (latestAddressDate == null || !utcDate.isBefore(latestAddressDate!)) {
      latestAddressDate = utcDate;
      latestAddress = identity.address;
    }

    final displayName = identity.displayName;
    if (displayName != null &&
        displayName.isNotEmpty &&
        (latestDisplayNameDate == null ||
            !utcDate.isBefore(latestDisplayNameDate!))) {
      latestDisplayNameDate = utcDate;
      latestDisplayName = displayName;
    }

    final precedence = header.precedence?.trim().toLowerCase();
    if (precedence == 'bulk' || precedence == 'list' || precedence == 'junk') {
      hasBulkPrecedence = true;
    }
  }
}

InboxAnalysisResult _analyzeHeaders({
  required List<MessageHeader> headers,
  required RuleBasedHeaderAnalyzer analyzer,
  required Map<String, SenderCategory> overrides,
  required DateTime analyzedAt,
  required bool ranInIsolate,
}) {
  if (headers.isEmpty) {
    return InboxAnalysisResult(
      totalMessages: 0,
      senders: const <SenderAnalysis>[],
      topNoisiestSenders: const <SenderAnalysis>[],
      noiseScore: 0,
      noiseLevel: InboxNoiseLevel.calm,
      aggregates: const <SenderAggregate>[],
      ranInIsolate: ranInIsolate,
      analyzedAt: analyzedAt,
    );
  }

  final groups = <String, _SenderGroupAccumulator>{};

  for (final header in headers) {
    final identity = parseSenderIdentity(
      header.fromAddress,
      header.fromDisplayName,
    );
    final listId = normalizeListId(header.listId);
    final key = groupKeyFor(
      domain: identity.domain,
      listId: listId,
      address: identity.address,
    );
    final unsubscribe = parseListUnsubscribe(
      header.listUnsubscribe,
      header.listUnsubscribePost,
    );

    final group = groups.putIfAbsent(
      key,
      () => _SenderGroupAccumulator(
        senderKey: key,
        senderDomain: identity.domain,
        listId: listId,
      ),
    );
    group.add(header, identity, unsubscribe);
  }

  final senderAnalyses = <SenderAnalysis>[];
  for (final group in groups.values) {
    final messageCount = group.headers.length;
    final firstSeen = group.firstSeen!;
    final lastSeen = group.lastSeen!;
    final emailsPerMonth = InboxAnalysisEngine.monthlyRate(
      messageCount: messageCount,
      firstSeen: firstSeen,
      lastSeen: lastSeen,
    );

    final mergedUnsubscribe = mergeParsedUnsubscribe(group.unsubscribeEntries);
    final classification = analyzer.classifyWithConfidence(group.headers);
    // Per-recipient (tokenised) addresses are reduced to their domain.
    final primaryAddress = privacySafeSenderAddress(group.latestAddress ?? '');

    var override = overrides[group.senderKey.toLowerCase()];
    if (override == null && group.senderDomain.isNotEmpty) {
      override = overrides['domain:${group.senderDomain}'];
    }
    override ??= overrides[primaryAddress];
    if (override == null) {
      for (final address in group.observedAddresses) {
        final match = overrides[address];
        if (match != null) {
          override = match;
          break;
        }
      }
    }

    final effectiveCategory = override ?? classification.category;
    final noiseContribution = _computeSenderNoiseContribution(
      category: effectiveCategory,
      emailsPerMonth: emailsPerMonth,
      messageCount: messageCount,
      hasUnsubscribe: mergedUnsubscribe.hasAny,
      hasBulkPrecedence: group.hasBulkPrecedence,
    );

    senderAnalyses.add(
      SenderAnalysis(
        senderKey: group.senderKey,
        primaryAddress: primaryAddress,
        senderDomain: group.senderDomain,
        listId: group.listId,
        displayName: group.latestDisplayName,
        messageCount: messageCount,
        firstSeen: firstSeen,
        lastSeen: lastSeen,
        emailsPerMonth: emailsPerMonth,
        // Keep only the method and host in analysis results: full targets
        // often carry per-user tokens and are re-read from fresh headers
        // only when the user unsubscribes.
        unsubscribeInfo: ParsedUnsubscribe(
          bestMethod: mergedUnsubscribe.bestMethod,
          hasOneClickPost: mergedUnsubscribe.hasOneClickPost,
          knownHost: mergedUnsubscribe.targetHost,
        ),
        detectedCategory: classification.category,
        confidence: classification.confidence,
        matchedSignals: classification.matchedSignals,
        userCategoryOverride: override,
        noiseContribution: noiseContribution,
      ),
    );
  }

  return _finalizeResult(
    totalMessages: headers.length,
    senders: senderAnalyses,
    ranInIsolate: ranInIsolate,
    analyzedAt: analyzedAt,
  );
}

InboxAnalysisResult _finalizeResult({
  required int totalMessages,
  required List<SenderAnalysis> senders,
  required bool ranInIsolate,
  required DateTime analyzedAt,
}) {
  final recomputed = <SenderAnalysis>[];
  for (final sender in senders) {
    final hasBulk = sender.matchedSignals.any(
      (signal) => signal.startsWith('precedence:'),
    );
    recomputed.add(
      sender.copyWith(
        noiseContribution: _computeSenderNoiseContribution(
          category: sender.effectiveCategory,
          emailsPerMonth: sender.emailsPerMonth,
          messageCount: sender.messageCount,
          hasUnsubscribe: sender.unsubscribeInfo.hasAny,
          hasBulkPrecedence: hasBulk,
        ),
      ),
    );
  }
  recomputed.sort((a, b) {
    final byNoise = b.noiseContribution.compareTo(a.noiseContribution);
    if (byNoise != 0) {
      return byNoise;
    }
    final byRate = b.emailsPerMonth.compareTo(a.emailsPerMonth);
    if (byRate != 0) {
      return byRate;
    }
    final byCount = b.messageCount.compareTo(a.messageCount);
    if (byCount != 0) {
      return byCount;
    }
    return a.senderKey.compareTo(b.senderKey);
  });

  const maxTop = InboxAnalysisEngine.maxTopNoisiestSenders;
  final topTen = recomputed.take(maxTop).toList(growable: false);
  final noiseScore = _computeInboxNoiseScore(
    totalMessages: totalMessages,
    senders: recomputed,
  );
  final aggregates = <SenderAggregate>[
    for (final sender in recomputed) sender.toAggregate(),
  ];

  return InboxAnalysisResult(
    totalMessages: totalMessages,
    senders: List<SenderAnalysis>.unmodifiable(recomputed),
    topNoisiestSenders: List<SenderAnalysis>.unmodifiable(topTen),
    noiseScore: noiseScore,
    noiseLevel: _noiseLevelFor(noiseScore),
    aggregates: List<SenderAggregate>.unmodifiable(aggregates),
    ranInIsolate: ranInIsolate,
    analyzedAt: analyzedAt,
  );
}

double _computeSenderNoiseContribution({
  required SenderCategory category,
  required double emailsPerMonth,
  required int messageCount,
  required bool hasUnsubscribe,
  required bool hasBulkPrecedence,
}) {
  var weight = switch (category) {
    SenderCategory.promotions => 1.25,
    SenderCategory.jobAlerts => 1.15,
    SenderCategory.social => 1.10,
    SenderCategory.newsletters => 1.00,
    SenderCategory.forums => 0.90,
    SenderCategory.productUpdates => 0.85,
    SenderCategory.other => 0.70,
    SenderCategory.travel => 0.45,
    SenderCategory.finance => 0.35,
  };

  if ((hasUnsubscribe || hasBulkPrecedence) && weight < 0.85) {
    weight = 0.85;
  }

  final frequencyComponent = emailsPerMonth * weight;
  final volumeComponent = math.log(1 + messageCount) * weight * 0.75;
  final raw = frequencyComponent + volumeComponent;
  return (raw * 100).round() / 100.0;
}

int _computeInboxNoiseScore({
  required int totalMessages,
  required List<SenderAnalysis> senders,
}) {
  if (totalMessages == 0 || senders.isEmpty) {
    return 0;
  }

  var totalContribution = 0.0;
  var bulkMessageCount = 0;

  for (final sender in senders) {
    totalContribution += sender.noiseContribution;
    if (sender.unsubscribeInfo.hasAny ||
        sender.effectiveCategory == SenderCategory.promotions ||
        sender.effectiveCategory == SenderCategory.newsletters ||
        sender.effectiveCategory == SenderCategory.jobAlerts ||
        sender.effectiveCategory == SenderCategory.social) {
      bulkMessageCount += sender.messageCount;
    }
  }

  final bulkRatio = bulkMessageCount / totalMessages;
  final weightedSignal = totalContribution + (bulkRatio * 8.0);
  final normalized = 100.0 * (1.0 - math.exp(-weightedSignal / 55.0));
  return normalized.round().clamp(1, 100);
}

InboxNoiseLevel _noiseLevelFor(int score) {
  if (score < 25) {
    return InboxNoiseLevel.calm;
  }
  if (score < 50) {
    return InboxNoiseLevel.moderate;
  }
  if (score < 75) {
    return InboxNoiseLevel.noisy;
  }
  return InboxNoiseLevel.overwhelming;
}
