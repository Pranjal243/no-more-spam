import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/core/core.dart';

void main() {
  group('MessageHeader', () {
    test('supports value equality and copyWith', () {
      final date = DateTime.utc(2026, 11, 14, 9);
      final header = MessageHeader(
        uid: 42,
        fromAddress: 'news@example.com',
        fromDisplayName: 'Example News',
        subject: 'Weekly Digest',
        date: date,
        listUnsubscribe: '<https://example.com/unsub>',
        listUnsubscribePost: 'List-Unsubscribe=One-Click',
        listId: '<news.example.com>',
        precedence: 'bulk',
      );

      final copy = header.copyWith(uid: 43);
      expect(copy.uid, 43);
      expect(copy.fromAddress, 'news@example.com');
      expect(copy, isNot(equals(header)));
      expect(header.copyWith(), equals(header));
    });

    test('redacts email address and subject in toString', () {
      final header = MessageHeader(
        uid: 7,
        fromAddress: 'private.sender@example.com',
        subject: 'Confidential Statement',
        date: DateTime.utc(2026, 11, 14),
      );

      final rendered = header.toString();
      expect(rendered, isNot(contains('private.sender@example.com')));
      expect(rendered, isNot(contains('Confidential Statement')));
      expect(rendered, contains('uid: 7'));
    });
  });

  group('ProviderCredentials', () {
    test('redacts email and secret in toString', () {
      const credentials = ProviderCredentials(
        email: 'user@example.com',
        secret: 'abcd-efgh-ijkl-mnop',
      );

      final rendered = credentials.toString();
      expect(rendered, isNot(contains('user@example.com')));
      expect(rendered, isNot(contains('abcd-efgh-ijkl-mnop')));
      expect(rendered, equals('ProviderCredentials(***)'));
    });
  });
}
