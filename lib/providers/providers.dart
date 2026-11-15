export '../../core/errors/app_exception.dart'
    show
        AuthFailed,
        ImapCancelledException,
        NetworkError,
        ProviderNotFoundException,
        ServerRejected,
        TimeoutError,
        TlsError;
export '../../core/models/email_message.dart' show EmailMessage;
export '../../core/models/message_header.dart' show MessageHeader;
export '../../core/models/provider_capabilities.dart' show ProviderCapabilities;
export '../../core/models/provider_credentials.dart' show ProviderCredentials;
export '../../core/models/sync_state.dart' show SyncState;
export 'email_provider.dart';
export 'imap/cancellation_token.dart';
export 'imap/imap_config.dart';
export 'imap/imap_fetch_result.dart';
export 'imap/imap_reader_service.dart';
export 'provider_preset.dart';
export 'provider_registry.dart';
export 'stubs/provider_stubs.dart';
