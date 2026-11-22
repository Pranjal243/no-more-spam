import 'package:flutter/foundation.dart';

import 'rule_based_header_analyzer.dart';

/// Sanitized aggregate features passed to an optional on-device AI adapter.
///
/// Contains zero raw message bodies, subjects, or user credentials.
@immutable
final class OnDeviceAiClassificationInput {
  /// Creates an [OnDeviceAiClassificationInput].
  const OnDeviceAiClassificationInput({
    required this.senderDomain,
    required this.heuristic,
    required this.messageCount,
    this.listId,
  });

  /// Normalized sender email domain.
  final String senderDomain;

  /// Optional normalized RFC 2919 `List-Id`.
  final String? listId;

  /// Baseline classification computed by [RuleBasedHeaderAnalyzer].
  final SenderClassification heuristic;

  /// Total messages observed in this sender group.
  final int messageCount;
}

/// Optional, strictly device-local classification adapter.
///
/// Off by default (`const DisabledOnDeviceAiAdapter()`). Implementations must
/// never transmit email metadata or headers over any network or cloud AI API.
abstract interface class OnDeviceAiAdapter {
  /// Whether this device exposes a compatible local runtime.
  bool get isSupported;

  /// Whether the user has explicitly opted in to on-device AI refinement.
  bool get isEnabled;

  /// Optionally refines [input] using strictly device-local inference.
  ///
  /// Returns `null` when unavailable, disabled, or uncertain so the caller
  /// falls back cleanly to [OnDeviceAiClassificationInput.heuristic].
  Future<SenderClassification?> refineClassification(
    OnDeviceAiClassificationInput input,
  );
}

/// Default no-op implementation keeping on-device AI completely off.
final class DisabledOnDeviceAiAdapter implements OnDeviceAiAdapter {
  /// Creates a disabled [OnDeviceAiAdapter].
  const DisabledOnDeviceAiAdapter();

  @override
  bool get isSupported => false;

  @override
  bool get isEnabled => false;

  @override
  Future<SenderClassification?> refineClassification(
    OnDeviceAiClassificationInput input,
  ) async {
    return null;
  }
}
