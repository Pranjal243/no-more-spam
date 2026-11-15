import '../../core/errors/app_exception.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/provider_guides.dart';

/// Maps typed IMAP and connection exceptions into plain-language copy.
abstract final class ImapErrorMapper {
  /// Returns a localized, non-sensitive error explanation for [error].
  static String messageFor({
    required Object error,
    required ProviderGuide guide,
    required AppLocalizations l10n,
  }) {
    if (error is AuthFailed) {
      if (guide.id == 'icloud_imap') {
        return l10n.errorAuthFailedIcloud;
      }
      return l10n.errorAuthFailedGeneral;
    }
    if (error is TimeoutError) {
      return l10n.errorTimeout;
    }
    if (error is NetworkError) {
      return l10n.errorNetwork(guide.imapPreset.host);
    }
    if (error is TlsError) {
      return l10n.errorTls;
    }
    if (error is ServerRejected) {
      return l10n.errorServerRejected;
    }
    if (error is ProviderConnectionException) {
      return l10n.errorConnectionMissingHost;
    }
    return l10n.errorGeneric;
  }
}
