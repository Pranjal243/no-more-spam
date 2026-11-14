import 'package:flutter/foundation.dart';

/// Provider-agnostic representation of a single email message header.
///
/// Only lightweight metadata required for local sender grouping and unsubscribe
/// detection is represented here. Subjects are kept in memory only during
/// analysis and must never be persisted to disk.
@immutable
final class MessageHeader {
  /// Creates an immutable [MessageHeader].
  const MessageHeader({
    required this.uid,
    required this.fromAddress,
    required this.date,
    this.fromDisplayName,
    this.subject,
    this.listUnsubscribe,
    this.listUnsubscribePost,
    this.listId,
    this.precedence,
    this.folder = 'INBOX',
  });

  /// Provider-scoped unique identifier (e.g., IMAP UID).
  final int uid;

  /// Normalized sender email address.
  final String fromAddress;

  /// Optional display name from the `From` header.
  final String? fromDisplayName;

  /// Optional message subject kept in memory only; never persisted.
  final String? subject;

  /// Timestamp parsed from the `Date` header (UTC recommended).
  final DateTime date;

  /// Raw `List-Unsubscribe` header value, if present.
  final String? listUnsubscribe;

  /// Raw `List-Unsubscribe-Post` header value for RFC 8058 one-click.
  final String? listUnsubscribePost;

  /// Raw `List-Id` header value, if present.
  final String? listId;

  /// Raw `Precedence` header value, if present.
  final String? precedence;

  /// Mailbox folder name from which this header was fetched.
  final String folder;

  /// Returns a copy of this header with the given fields replaced.
  MessageHeader copyWith({
    int? uid,
    String? fromAddress,
    String? fromDisplayName,
    String? subject,
    DateTime? date,
    String? listUnsubscribe,
    String? listUnsubscribePost,
    String? listId,
    String? precedence,
    String? folder,
  }) {
    return MessageHeader(
      uid: uid ?? this.uid,
      fromAddress: fromAddress ?? this.fromAddress,
      fromDisplayName: fromDisplayName ?? this.fromDisplayName,
      subject: subject ?? this.subject,
      date: date ?? this.date,
      listUnsubscribe: listUnsubscribe ?? this.listUnsubscribe,
      listUnsubscribePost: listUnsubscribePost ?? this.listUnsubscribePost,
      listId: listId ?? this.listId,
      precedence: precedence ?? this.precedence,
      folder: folder ?? this.folder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is MessageHeader &&
        other.uid == uid &&
        other.fromAddress == fromAddress &&
        other.fromDisplayName == fromDisplayName &&
        other.subject == subject &&
        other.date == date &&
        other.listUnsubscribe == listUnsubscribe &&
        other.listUnsubscribePost == listUnsubscribePost &&
        other.listId == listId &&
        other.precedence == precedence &&
        other.folder == folder;
  }

  @override
  int get hashCode => Object.hash(
        uid,
        fromAddress,
        fromDisplayName,
        subject,
        date,
        listUnsubscribe,
        listUnsubscribePost,
        listId,
        precedence,
        folder,
      );

  /// Redacts email addresses and subjects to prevent accidental logging.
  @override
  String toString() {
    return 'MessageHeader(uid: $uid, folder: $folder, '
        'date: ${date.toIso8601String()}, '
        'hasUnsubscribe: ${listUnsubscribe != null})';
  }
}
