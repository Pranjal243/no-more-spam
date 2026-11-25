import 'package:flutter/foundation.dart';

import 'unsubscribe_method.dart';

/// Where a sender stands in the unsubscribe flow.
enum UnsubscribeStatus {
  /// Never unsubscribed from the app.
  none,

  /// Queued in the current batch.
  pending,

  /// A one-click (RFC 8058) request was accepted with a 2xx response. This
  /// means *requested*, not done: the sender still has to act on it.
  requested,

  /// The unsubscribe page or a prefilled email was opened for the user.
  openedLink,

  /// The app could not act; see [UnsubscribeAttentionReason].
  needsAttention,

  /// Mail arrived after the request time (found by a later scan).
  stillReceiving,
}

/// Why a sender needs attention. Codes only: never URLs or server text.
enum UnsubscribeAttentionReason {
  /// Fresh headers could not be fetched from the mailbox.
  headersUnavailable,

  /// The latest message no longer offers a usable unsubscribe option.
  noUnsubscribeOption,

  /// The server answered the one-click request with an error status.
  serverRejected,

  /// The server did not answer in time or the connection failed.
  noResponse,

  /// More than the allowed number of redirects.
  tooManyRedirects,

  /// The target or a redirect was not HTTPS.
  insecureTarget,

  /// The browser tab or mail app could not be opened.
  couldNotOpen,
}

/// The locally stored unsubscribe state of one sender. Holds no URLs or
/// addresses: only the status, the method used, a reason code, the HTTP
/// status code and the request time.
@immutable
final class UnsubscribeRecord {
  /// Creates an [UnsubscribeRecord].
  const UnsubscribeRecord({
    required this.status,
    this.requestedAt,
    this.method,
    this.reason,
    this.httpStatus,
  });

  /// Restores a record saved with [toJson]; unknown values become [none].
  factory UnsubscribeRecord.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      return none;
    }
    final status = _byName(UnsubscribeStatus.values, json['status']);
    if (status == null) {
      return none;
    }
    final rawAt = json['requestedAt'];
    final httpStatus = json['httpStatus'];
    return UnsubscribeRecord(
      status: status,
      requestedAt: rawAt is String ? DateTime.tryParse(rawAt)?.toUtc() : null,
      method: _byName(UnsubscribeMethod.values, json['method']),
      reason: _byName(UnsubscribeAttentionReason.values, json['reason']),
      httpStatus: httpStatus is int ? httpStatus : null,
    );
  }

  /// No unsubscribe activity.
  static const UnsubscribeRecord none =
      UnsubscribeRecord(status: UnsubscribeStatus.none);

  /// Current status.
  final UnsubscribeStatus status;

  /// When the request was made or the link opened (UTC).
  final DateTime? requestedAt;

  /// Method used for the last attempt.
  final UnsubscribeMethod? method;

  /// Why the sender needs attention, when [status] is
  /// [UnsubscribeStatus.needsAttention].
  final UnsubscribeAttentionReason? reason;

  /// HTTP status of a rejected one-click request.
  final int? httpStatus;

  /// Whether the sender was asked to stop (request sent or link opened).
  bool get wasRequested =>
      status == UnsubscribeStatus.requested ||
      status == UnsubscribeStatus.openedLink ||
      status == UnsubscribeStatus.stillReceiving;

  /// Returns [UnsubscribeStatus.stillReceiving] when mail arrived after the
  /// request (or the link was opened); otherwise this record unchanged.
  UnsubscribeRecord withMailReceivedAt(DateTime lastReceivedAt) {
    final at = requestedAt;
    final awaitingEffect = status == UnsubscribeStatus.requested ||
        status == UnsubscribeStatus.openedLink;
    if (!awaitingEffect || at == null || !lastReceivedAt.isAfter(at)) {
      return this;
    }
    return UnsubscribeRecord(
      status: UnsubscribeStatus.stillReceiving,
      requestedAt: at,
      method: method,
    );
  }

  /// Serializes this record (no URLs, addresses or server text).
  Map<String, Object?> toJson() => <String, Object?>{
        'status': status.name,
        if (requestedAt != null)
          'requestedAt': requestedAt!.toUtc().toIso8601String(),
        if (method != null) 'method': method!.name,
        if (reason != null) 'reason': reason!.name,
        if (httpStatus != null) 'httpStatus': httpStatus,
      };

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final value in values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is UnsubscribeRecord &&
      other.status == status &&
      other.requestedAt == requestedAt &&
      other.method == method &&
      other.reason == reason &&
      other.httpStatus == httpStatus;

  @override
  int get hashCode =>
      Object.hash(status, requestedAt, method, reason, httpStatus);
}
