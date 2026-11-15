import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'InboxReset';

  @override
  String get navConnectLabel => 'Connect';

  @override
  String get navReviewLabel => 'Review';

  @override
  String get navFinishLabel => 'Finish';

  @override
  String get connectPlaceholderTitle => 'Connect a Mailbox';

  @override
  String get connectPlaceholderBody =>
      'Pick your email provider or enter your email address below. '
      'All credentials stay in device secure storage.';

  @override
  String get reviewPlaceholderTitle => 'Review Senders';

  @override
  String get reviewPlaceholderBody =>
      'Grouped newsletters, noise score, unsubscribe actions, and '
      'account-deletion guides will appear here after scanning.';

  @override
  String get finishPlaceholderTitle => 'Finish & Clean Up';

  @override
  String get finishPlaceholderBody =>
      'Remove your provider app password and wipe local app data when you '
      'are done.';

  @override
  String get privacyBadgeLabel => '100% On-Device & Read-Only';

  @override
  String get connectEmailLabel => 'Email address (optional)';

  @override
  String get connectEmailHint => 'name@example.com';

  @override
  String connectMatchedProviderHint(String providerName) =>
      'Detected $providerName from your email domain.';

  @override
  String get connectWhyNeedThisLabel => 'Why do I need this?';

  @override
  String get connectPrivacySheetTitle => 'Why use an app password?';

  @override
  String get connectPrivacySheetBody1 =>
      'An app password is a separate, revocable passcode just for InboxReset. '
      'You never share your main email password.';

  @override
  String get connectPrivacySheetBody2 =>
      'InboxReset connects straight from your phone using read-only IMAP '
      '(EXAMINE and BODY.PEEK). It never marks mail as read, deletes messages, '
      'or sends mail.';

  @override
  String get connectPrivacySheetBody3 =>
      'Your app password stays inside your device Keychain or Keystore, is '
      'never uploaded or logged, and can be revoked on your provider\'s '
      'security page anytime.';

  @override
  String get connectPrivacySheetClose => 'Got it';

  @override
  String get connectMoreComingSoonTitle => 'More coming soon';

  @override
  String get connectMoreComingSoonSubtitle =>
      'Outlook, Custom IMAP & Fastmail support planned';

  @override
  String get connectStartSetupButton => 'Start setup';

  @override
  String get connectSelectProviderPrompt =>
      'Choose a provider above to begin.';

  @override
  String wizardStepCounter(int current, int total) =>
      'Step $current of $total';

  @override
  String get wizardBackLabel => 'Back';

  @override
  String get wizardDoneNextLabel => 'Done, next';

  @override
  String get wizardOpenBrowserFailed =>
      'Could not open the browser tab. Please open the provider security '
      'page manually.';

  @override
  String get wizardInputEmailLabel => 'Email address';

  @override
  String get wizardInputEmailHint => 'you@example.com';

  @override
  String get wizardInputEmailRequired =>
      'Enter your email address before testing.';

  @override
  String get wizardInputPasswordLabel => 'App password';

  @override
  String get wizardInputPasswordHint => 'Paste generated app password';

  @override
  String get wizardInputPasswordRequired =>
      'Paste or enter your app password before testing.';

  @override
  String get wizardPasteLabel => 'Paste';

  @override
  String get wizardPasteEmptyNotice =>
      'Clipboard does not contain any text to paste.';

  @override
  String get wizardShowPasswordLabel => 'Show password';

  @override
  String get wizardHidePasswordLabel => 'Hide password';

  @override
  String get wizardClearClipboardPrompt =>
      'Your app password was pasted from the clipboard.';

  @override
  String get wizardClearClipboardButton => 'Clear clipboard';

  @override
  String get wizardClipboardCleared => 'Clipboard cleared.';

  @override
  String get wizardTestConnectionLabel => 'Test connection';

  @override
  String get wizardTestingConnectionLabel => 'Testing connection…';

  @override
  String wizardSuccessTitle(String providerName) =>
      'Connected to $providerName';

  @override
  String get wizardSuccessBody =>
      'Read-only IMAP verified. Your app password is stored securely on this '
      'device only.';

  @override
  String get wizardGoToReviewLabel => 'Continue to Review';

  @override
  String get errorAuthFailedGeneral =>
      'Sign-in was rejected. Make sure you pasted a newly generated app '
      'password (not your main account password) and that two-factor '
      'authentication is enabled.';

  @override
  String get errorAuthFailedIcloud =>
      'Apple rejected sign-in after trying both your iCloud username and full '
      'address. Check that two-factor authentication is on and that your '
      'app-specific password keeps its dashes.';

  @override
  String errorNetwork(String host) =>
      'Could not reach $host. Check your Wi-Fi or cellular connection and try '
      'again.';

  @override
  String get errorTimeout =>
      'The mail server took too long to respond. Check your connection or VPN '
      'and try again.';

  @override
  String get errorTls =>
      'Could not verify a secure encrypted connection to the mail server. '
      'Check your device date/time or network proxy.';

  @override
  String get errorServerRejected =>
      'The mail server refused read-only mailbox access. Check that IMAP '
      'access is turned on in your provider settings, then try again.';

  @override
  String get errorConnectionMissingHost =>
      'Missing mail server configuration for this provider. Please re-select '
      'your provider.';

  @override
  String get errorGeneric =>
      'Something went wrong while testing your connection. Please double-check '
      'your details and try again.';

  @override
  String get finishRevokeSectionTitle => 'Revoke your app password';

  @override
  String get finishProviderPickerLabel => 'Provider guide';

  @override
  String finishLastVerified(String date) => 'Guide verified $date';

  @override
  String get finishWipeButtonLabel => 'Wipe local credentials & data';

  @override
  String get finishWipeSuccessMessage =>
      'All local credentials and cached data were removed from this device.';

  @override
  String get guideLoadErrorFallback => 'Showing built-in offline guides.';
}
