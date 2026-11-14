import '../core/models/message_header.dart';
import 'sender_category.dart';

/// Contract for local, isolate-ready analysis of [MessageHeader] batches.
///
/// Implementations run purely on-device using header heuristics (and optional
/// device-local models if supported) with zero network or cloud AI calls.
abstract interface class HeaderAnalyzer {
  /// Classifies a sender's [headers] into a local [SenderCategory].
  SenderCategory classifySender(List<MessageHeader> headers);
}
