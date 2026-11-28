import 'package:flutter/foundation.dart';

import '../core/models/unsubscribe_method.dart';
import '../core/models/unsubscribe_record.dart';
import '../data/local_sync_state_store.dart';
import 'header_parsing.dart';
import 'sender_category.dart';

/// Qualitative summary band for an inbox's [InboxAnalysisResult.noiseScore].
enum InboxNoiseLevel {
  /// Low subscription volume and minimal automated clutter (`0..24`).
  calm,

  /// Noticeable recurring digests or marketing mail (`25..49`).
  moderate,

  /// High recurring noise from newsletters, promos, or alerts (`50..74`).
  noisy,

  /// Severe inbox overload dominated by bulk mail (`75..100`).
  overwhelming,
}

/// In-memory analysis result for one grouped sender (`List-Id` or domain).
@immutable
final class SenderAnalysis {
  /// Creates a [SenderAnalysis].
  const SenderAnalysis({
    required this.senderKey,
    required this.primaryAddress,
    required this.senderDomain,
    required this.messageCount,
    required this.firstSeen,
    required this.lastSeen,
    required this.emailsPerMonth,
    required this.unsubscribeInfo,
    required this.detectedCategory,
    required this.confidence,
    required this.noiseContribution,
    this.listId,
    this.displayName,
    this.matchedSignals = const <String>[],
    this.userCategoryOverride,
    this.unsubscribeRecord = UnsubscribeRecord.none,
    this.deletionGuideOpenedAt,
  });

  /// Canonical grouping key (`list:<listId>`, `domain:<domain>`, or address).
  final String senderKey;

  /// Normalized representative sender email address.
  final String primaryAddress;

  /// Normalized sender domain (empty if missing or malformed).
  final String senderDomain;

  /// Normalized RFC 2919 `List-Id` when messages share a list identifier.
  final String? listId;

  /// Decoded display name for UI presentation.
  final String? displayName;

  /// Total messages observed in this sender group.
  final int messageCount;

  /// Earliest `Date` timestamp in UTC observed for this sender group.
  final DateTime firstSeen;

  /// Latest `Date` timestamp in UTC observed for this sender group.
  final DateTime lastSeen;

  /// Estimated monthly email rate based on [firstSeen]..[lastSeen].
  final double emailsPerMonth;

  /// Parsed `List-Unsubscribe` and `List-Unsubscribe-Post` options.
  final ParsedUnsubscribe unsubscribeInfo;

  /// Category predicted by the local rule analyzer (or optional device AI).
  final SenderCategory detectedCategory;

  /// Classification confidence score normalized in `[0.0, 1.0]`.
  final double confidence;

  /// Non-PII rule identifiers that fired during local classification.
  final List<String> matchedSignals;

  /// Optional local user override persisted across re-analyses.
  final SenderCategory? userCategoryOverride;

  /// Weighted contribution used to rank the noisiest senders.
  final double noiseContribution;

  /// Unsubscribe status of this sender (stored locally, no URLs).
  final UnsubscribeRecord unsubscribeRecord;

  /// When the user last opened the Delete-account panel for this sender
  /// (local only; used for the Finish summary).
  final DateTime? deletionGuideOpenedAt;

  /// Preferred unsubscribe method (`oneClick` > `https` > `mailto` > `none`).
  UnsubscribeMethod get unsubscribeMethod => unsubscribeInfo.bestMethod;

  /// Effective category respecting any [userCategoryOverride].
  SenderCategory get effectiveCategory =>
      userCategoryOverride ?? detectedCategory;

  /// Whether a local user override is active for this sender.
  bool get isUserOverridden => userCategoryOverride != null;

  /// Returns a copy with updated classification or override values.
  SenderAnalysis copyWith({
    SenderCategory? detectedCategory,
    double? confidence,
    List<String>? matchedSignals,
    SenderCategory? userCategoryOverride,
    bool clearUserCategoryOverride = false,
    double? noiseContribution,
    UnsubscribeRecord? unsubscribeRecord,
    DateTime? deletionGuideOpenedAt,
  }) {
    return SenderAnalysis(
      senderKey: senderKey,
      primaryAddress: primaryAddress,
      senderDomain: senderDomain,
      listId: listId,
      displayName: displayName,
      messageCount: messageCount,
      firstSeen: firstSeen,
      lastSeen: lastSeen,
      emailsPerMonth: emailsPerMonth,
      unsubscribeInfo: unsubscribeInfo,
      detectedCategory: detectedCategory ?? this.detectedCategory,
      confidence: confidence ?? this.confidence,
      matchedSignals: matchedSignals ?? this.matchedSignals,
      userCategoryOverride: clearUserCategoryOverride
          ? null
          : (userCategoryOverride ?? this.userCategoryOverride),
      noiseContribution: noiseContribution ?? this.noiseContribution,
      unsubscribeRecord: unsubscribeRecord ?? this.unsubscribeRecord,
      deletionGuideOpenedAt:
          deletionGuideOpenedAt ?? this.deletionGuideOpenedAt,
    );
  }

  /// Converts this analysis to a privacy-safe [SenderAggregate].
  ///
  /// Subjects and message bodies are strictly excluded.
  SenderAggregate toAggregate() {
    return SenderAggregate(
      senderAddress: primaryAddress,
      displayName: displayName,
      senderKey: senderKey,
      senderDomain: senderDomain.isEmpty ? null : senderDomain,
      listId: listId,
      messageCount: messageCount,
      firstReceivedAt: firstSeen,
      lastReceivedAt: lastSeen,
      emailsPerMonth: emailsPerMonth,
      hasListUnsubscribe: unsubscribeInfo.hasAny,
      hasOneClickUnsubscribe: unsubscribeInfo.isOneClick,
      unsubscribeMethod: unsubscribeMethod,
      unsubscribeHost: unsubscribeInfo.targetHost,
      category: detectedCategory,
      categoryConfidence: confidence,
      userCategoryOverride: userCategoryOverride,
      unsubscribe: unsubscribeRecord,
      deletionGuideOpenedAt: deletionGuideOpenedAt,
    );
  }
}

/// Complete on-device analysis summary for a batch of [MessageHeader]s.
@immutable
final class InboxAnalysisResult {
  /// Creates an [InboxAnalysisResult].
  const InboxAnalysisResult({
    required this.totalMessages,
    required this.senders,
    required this.topNoisiestSenders,
    required this.noiseScore,
    required this.noiseLevel,
    required this.aggregates,
    required this.ranInIsolate,
    required this.analyzedAt,
  });

  /// Total number of headers evaluated.
  final int totalMessages;

  /// All grouped senders ordered by noisiness descending.
  final List<SenderAnalysis> senders;

  /// Top 10 noisiest senders ordered by noisiness descending.
  final List<SenderAnalysis> topNoisiestSenders;

  /// Overall inbox Noise Score clamped to `[0, 100]`.
  final int noiseScore;

  /// Qualitative band corresponding to [noiseScore].
  final InboxNoiseLevel noiseLevel;

  /// Privacy-safe aggregates ready for [SenderAggregateStore.saveAll].
  final List<SenderAggregate> aggregates;

  /// Whether heavy grouping and classification ran in a background isolate.
  final bool ranInIsolate;

  /// UTC timestamp when the analysis completed.
  final DateTime analyzedAt;

  /// Number of distinct sender groups discovered.
  int get uniqueSenders => senders.length;
}
