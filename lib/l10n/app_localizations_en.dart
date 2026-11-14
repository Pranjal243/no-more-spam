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
      'Read-only IMAP setup for Gmail, Yahoo, and iCloud will appear here. '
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
}
