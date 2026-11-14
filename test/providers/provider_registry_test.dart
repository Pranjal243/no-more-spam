import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/providers/providers.dart';

void main() {
  group('ProviderRegistry', () {
    test('withDefaults registers primary IMAP presets and future stubs', () {
      final registry = ProviderRegistry.withDefaults();

      expect(
        registry.ids,
        containsAll(<String>[
          'gmail_imap',
          'yahoo_imap',
          'icloud_imap',
          'outlook_future',
          'custom_imap_future',
          'jmap_future',
        ]),
      );

      final gmail = registry.resolve('gmail_imap');
      expect(gmail.capabilities.defaultHost, 'imap.gmail.com');
      expect(gmail.capabilities.defaultPort, 993);
      expect(gmail.capabilities.usesTls, isTrue);
      expect(gmail.capabilities.supportsReadOnlyExamine, isTrue);

      final yahoo = registry.resolve('yahoo_imap');
      expect(yahoo.capabilities.defaultHost, 'imap.mail.yahoo.com');

      final icloud = registry.resolve('icloud_imap');
      expect(icloud.capabilities.defaultHost, 'imap.mail.me.com');
    });

    test('resolve throws ProviderNotFoundException for unknown ids', () {
      final registry = ProviderRegistry();

      expect(
        () => registry.resolve('unknown_provider'),
        throwsA(isA<ProviderNotFoundException>()),
      );
    });

    test('prevents duplicate registration unless allowReplace is true', () {
      final registry = ProviderRegistry();
      registry.register(const GmailImapProviderStub());

      expect(
        () => registry.register(const GmailImapProviderStub()),
        throwsArgumentError,
      );

      registry.register(
        const GmailImapProviderStub(),
        allowReplace: true,
      );
      expect(registry.contains('gmail_imap'), isTrue);
    });

    test('stubs throw UnimplementedError with not implemented message', () {
      final registry = ProviderRegistry.withDefaults();
      const credentials = ProviderCredentials(
        email: 'user@example.com',
        secret: 'app-password',
      );

      for (final provider in registry.all) {
        expect(
          () => provider.connect(credentials),
          throwsA(
            isA<UnimplementedError>().having(
              (error) => error.message,
              'message',
              contains('not implemented'),
            ),
          ),
        );
        expect(
          provider.disconnect,
          throwsA(
            isA<UnimplementedError>().having(
              (error) => error.message,
              'message',
              contains('not implemented'),
            ),
          ),
        );
        expect(
          provider.listMessageHeaders,
          throwsA(
            isA<UnimplementedError>().having(
              (error) => error.message,
              'message',
              contains('not implemented'),
            ),
          ),
        );
      }
    });
  });
}
