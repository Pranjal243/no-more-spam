import 'package:flutter/foundation.dart';

import 'message_header.dart';

/// Read-only email header model (headers only; the app never reads bodies).
///
/// Kept in memory only during sync and unsubscribe; subjects must never be
/// persisted to disk or sent off-device.
@immutable
final class EmailMessage {
  /// Creates an immutable [EmailMessage].
  EmailMessage({
    required this.uid,
    required this.from,
    required this.subject,
    required this.date,
    Map<String, String> headers = const <String, String>{},
    this.fromDisplayName,
  }) : headers = Map<String, String>.unmodifiable(headers);

  /// IMAP unique identifier within the examined mailbox.
  final int uid;

  /// Normalized sender address from the `From` header.
  final String from;

  /// Optional decoded display name from the `From` header.
  final String? fromDisplayName;

  /// Decoded `Subject` header (empty string when missing).
  final String subject;

  /// Parsed message `Date` timestamp.
  final DateTime date;

  /// Unmodifiable map of lowercased header names to unfolded decoded values.
  final Map<String, String> headers;

  /// Converts this [EmailMessage] to a provider-agnostic [MessageHeader].
  MessageHeader toMessageHeader({String folder = 'INBOX'}) {
    return MessageHeader(
      uid: uid,
      fromAddress: from,
      fromDisplayName: fromDisplayName,
      subject: subject.isEmpty ? null : subject,
      date: date,
      listUnsubscribe: headers['list-unsubscribe'],
      listUnsubscribePost: headers['list-unsubscribe-post'],
      listId: headers['list-id'],
      precedence: headers['precedence'],
      folder: folder,
    );
  }

  /// Returns a copy of this message with updated fields.
  EmailMessage copyWith({
    int? uid,
    String? from,
    String? fromDisplayName,
    String? subject,
    DateTime? date,
    Map<String, String>? headers,
  }) {
    return EmailMessage(
      uid: uid ?? this.uid,
      from: from ?? this.from,
      fromDisplayName: fromDisplayName ?? this.fromDisplayName,
      subject: subject ?? this.subject,
      date: date ?? this.date,
      headers: headers ?? this.headers,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is EmailMessage &&
        other.uid == uid &&
        other.from == from &&
        other.fromDisplayName == fromDisplayName &&
        other.subject == subject &&
        other.date == date &&
        mapEquals(other.headers, headers);
  }

  @override
  int get hashCode => Object.hash(
        uid,
        from,
        fromDisplayName,
        subject,
        date,
        Object.hashAllUnordered(
          headers.entries.map((entry) => Object.hash(entry.key, entry.value)),
        ),
      );

  /// Redacts sender and subject to avoid leaking PII in logs.
  @override
  String toString() {
    return 'EmailMessage(uid: $uid, date: ${date.toIso8601String()})';
  }
}
