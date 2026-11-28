import 'package:flutter/foundation.dart';

import '../core/models/unsubscribe_record.dart';
import '../data/local_sync_state_store.dart';

/// Counts shown on the Finish screen, computed from the stored sender
/// aggregates only. Holds numbers, never subjects or message content.
@immutable
final class FinishSummary {
  /// Creates a [FinishSummary].
  const FinishSummary({
    required this.unsubscribed,
    required this.stillReceiving,
    required this.guidesOpened,
  });

  /// Computes the summary from stored [aggregates].
  factory FinishSummary.fromAggregates(Iterable<SenderAggregate> aggregates) {
    var unsubscribed = 0;
    var stillReceiving = 0;
    var guidesOpened = 0;
    for (final aggregate in aggregates) {
      switch (aggregate.unsubscribe.status) {
        case UnsubscribeStatus.requested:
        case UnsubscribeStatus.openedLink:
          unsubscribed++;
        case UnsubscribeStatus.stillReceiving:
          stillReceiving++;
        case UnsubscribeStatus.none:
        case UnsubscribeStatus.pending:
        case UnsubscribeStatus.needsAttention:
          break;
      }
      if (aggregate.deletionGuideOpenedAt != null) {
        guidesOpened++;
      }
    }
    return FinishSummary(
      unsubscribed: unsubscribed,
      stillReceiving: stillReceiving,
      guidesOpened: guidesOpened,
    );
  }

  /// Senders unsubscribed or with an unsubscribe request sent.
  final int unsubscribed;

  /// Senders that sent mail after an unsubscribe request.
  final int stillReceiving;

  /// Senders whose Delete-account guide was opened.
  final int guidesOpened;
}
