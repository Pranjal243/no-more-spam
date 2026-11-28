// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Off My List';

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
      'Pick your email provider or enter your email address below. All credentials stay in device secure storage.';

  @override
  String get reviewPlaceholderTitle => 'Review Senders';

  @override
  String get reviewPlaceholderBody =>
      'Grouped newsletters, noise score, unsubscribe actions, and account-deletion guides will appear here after scanning.';

  @override
  String get finishPlaceholderTitle => 'Finish & Clean Up';

  @override
  String get finishPlaceholderBody =>
      'Remove your provider app password and wipe local app data when you are done.';

  @override
  String get privacyBadgeLabel => '100% On-Device & Read-Only';

  @override
  String get connectEmailLabel => 'Email address (optional)';

  @override
  String get connectEmailHint => 'name@example.com';

  @override
  String connectMatchedProviderHint(String providerName) {
    return 'Detected $providerName from your email domain.';
  }

  @override
  String get connectWhyNeedThisLabel => 'Why do I need this?';

  @override
  String get connectPrivacySheetTitle => 'Why use an app password?';

  @override
  String get connectPrivacySheetBody1 =>
      'An app password is a separate, revocable passcode just for Off My List. You never share your main email password.';

  @override
  String get connectPrivacySheetBody2 =>
      'Off My List connects straight from your phone using read-only IMAP (EXAMINE and BODY.PEEK). It never marks mail as read, deletes messages, or sends mail.';

  @override
  String get connectPrivacySheetBody3 =>
      'Your app password stays inside your device Keychain or Keystore, is never uploaded or logged, and can be revoked on your provider\'s security page anytime.';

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
  String get connectSelectProviderPrompt => 'Choose a provider above to begin.';

  @override
  String wizardStepCounter(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get wizardBackLabel => 'Back';

  @override
  String get wizardDoneNextLabel => 'Done, next';

  @override
  String get wizardOpenBrowserFailed =>
      'Could not open the browser tab. Please open the provider security page manually.';

  @override
  String get wizardInputEmailLabel => 'Email address';

  @override
  String get wizardInputEmailHint => 'you@example.com';

  @override
  String get wizardInputEmailRequired =>
      'Enter your email address before testing.';

  @override
  String get wizardInputEmailInvalid =>
      'Enter a valid email address (for example, name@example.com).';

  @override
  String wizardSigningInAs(String email) {
    return 'Signing in as $email';
  }

  @override
  String get wizardEditEmailLabel => 'Edit';

  @override
  String wizardEmailDomainMismatchHint(String article, String providerName) {
    return 'This doesn\'t look like $article $providerName address. Is that right?';
  }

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
  String wizardSuccessTitle(String providerName) {
    return 'Connected to $providerName';
  }

  @override
  String get wizardSuccessBody =>
      'Read-only IMAP verified. Your app password is stored securely on this device only.';

  @override
  String get wizardGoToReviewLabel => 'Continue to Review';

  @override
  String get errorAuthFailedGeneral =>
      'Sign-in was rejected. Check that the email address is spelled correctly, that you pasted the newly generated app password (not your main account password), and that 2-Step Verification is on.';

  @override
  String get errorAuthFailedIcloud =>
      'Apple rejected sign-in after trying both your iCloud username and full address. Check that your email address is spelled correctly, two-factor authentication is on, and your app-specific password keeps its dashes.';

  @override
  String errorNetwork(String host) {
    return 'Could not reach $host. Check your Wi-Fi or cellular connection and try again.';
  }

  @override
  String get errorTimeout =>
      'The mail server took too long to respond. Check your connection or VPN and try again.';

  @override
  String get errorTls =>
      'Could not verify a secure encrypted connection to the mail server. Check your device date/time or network proxy.';

  @override
  String get errorServerRejected =>
      'The mail server refused read-only mailbox access. Check that IMAP access is turned on in your provider settings, then try again.';

  @override
  String get errorConnectionMissingHost =>
      'Missing mail server configuration for this provider. Please re-select your provider.';

  @override
  String get errorGeneric =>
      'Something went wrong while testing your connection. Please double-check your details and try again.';

  @override
  String get finishRevokeSectionTitle => 'Revoke your app password';

  @override
  String get finishProviderPickerLabel => 'Provider guide';

  @override
  String finishLastVerified(String date) {
    return 'Guide verified $date';
  }

  @override
  String get finishWipeButtonLabel => 'Wipe local credentials & data';

  @override
  String get finishWipeSuccessMessage =>
      'All local credentials and cached data were removed from this device.';

  @override
  String get guideLoadErrorFallback => 'Showing built-in offline guides.';

  @override
  String get scanSummaryBadge => 'Free Scan Summary';

  @override
  String get scanSummaryTitle => 'Your Inbox Snapshot';

  @override
  String get scanSummarySubtitle =>
      'Analyzed locally on your device. This summary is always free.';

  @override
  String get scanSummarySubscriptionsFound => 'Subscriptions found';

  @override
  String get scanSummaryMonthlyEmails => 'Est. emails / month';

  @override
  String get scanSummaryNoiseScore => 'Noise Score';

  @override
  String get scanSummaryTopSendersHeading => 'Top 5 noisiest senders';

  @override
  String get scanSummaryReviewCta => 'Review and unsubscribe';

  @override
  String get reviewSummaryNoiseLabel => 'Noise Score';

  @override
  String get reviewSummarySendersLabel => 'Senders found';

  @override
  String get reviewSummaryMonthlyLabel => 'Emails / month';

  @override
  String get reviewNoiseCalm => 'Calm';

  @override
  String get reviewNoiseModerate => 'Moderate';

  @override
  String get reviewNoiseNoisy => 'Noisy';

  @override
  String get reviewNoiseOverwhelming => 'Overwhelming';

  @override
  String get reviewStillReceivingTitle => 'Still receiving';

  @override
  String get reviewStillReceivingSubtitle =>
      'Spot senders that keep emailing after you unsubscribed';

  @override
  String get reviewDeleteAccountTitle => 'Delete my account';

  @override
  String get reviewDeleteAccountSubtitle =>
      'Open step-by-step account-deletion guides';

  @override
  String reviewComingSoonNotice(String featureName) {
    return '$featureName opens in a later step.';
  }

  @override
  String get reviewCategoryAll => 'All';

  @override
  String get categoryNewsletters => 'Newsletters';

  @override
  String get categoryPromotions => 'Promotions';

  @override
  String get categorySocial => 'Social';

  @override
  String get categoryJobAlerts => 'Job Alerts';

  @override
  String get categoryFinance => 'Finance';

  @override
  String get categoryTravel => 'Travel';

  @override
  String get categoryProductUpdates => 'Product Updates';

  @override
  String get categoryForums => 'Forums';

  @override
  String get categoryOther => 'Other';

  @override
  String get reviewSearchLabel => 'Search senders';

  @override
  String get reviewSearchHint => 'Search senders, domains, or lists';

  @override
  String get reviewClearSearchLabel => 'Clear search';

  @override
  String get reviewSortLabel => 'Sort senders';

  @override
  String get sortNoisiest => 'Noisiest first';

  @override
  String get sortMostMessages => 'Most emails';

  @override
  String get sortHighestFrequency => 'Highest / month';

  @override
  String get sortMostRecent => 'Most recent';

  @override
  String get sortAlphabetical => 'Name A–Z';

  @override
  String reviewKeepPromptHeadline(String category) {
    return 'Keep 1–2 favourites in $category';
  }

  @override
  String get reviewKeepPromptBodyZero =>
      'Pick 1–2 senders you truly enjoy reading, then bulk-select the rest to unsubscribe.';

  @override
  String reviewKeepPromptBodySome(int keptCount, int restCount) {
    String _temp0 = intl.Intl.pluralLogic(
      keptCount,
      locale: localeName,
      other: '$keptCount favourites',
      one: '1 favourite',
    );
    return 'Keeping $_temp0. Ready to select the remaining $restCount to unsubscribe.';
  }

  @override
  String reviewKeepPromptBodyMany(int keptCount) {
    return 'Keeping $keptCount favourites (recommended: 1–2). You can still select the rest.';
  }

  @override
  String get reviewKeepPromptPickCategory =>
      'Open a category tab to keep 1–2 favourites and select the rest to unsubscribe.';

  @override
  String reviewBulkSelectRestLabel(int count) {
    return 'Bulk-select rest ($count)';
  }

  @override
  String get reviewKeepButtonLabel => 'Keep';

  @override
  String get reviewUnsubscribeButtonLabel => 'Unsubscribe';

  @override
  String get reviewEditCategoryTitle => 'Edit category';

  @override
  String reviewEditCategoryReset(String category) {
    return 'Reset to detected ($category)';
  }

  @override
  String reviewSenderVolume(int count) {
    return '$count emails';
  }

  @override
  String reviewSenderFrequency(String rate) {
    return '$rate/mo';
  }

  @override
  String reviewSenderLastSeen(String date) {
    return 'Last: $date';
  }

  @override
  String get unsubscribeMethodOneClick => 'One-click';

  @override
  String get unsubscribeMethodHttps => 'Web link';

  @override
  String get unsubscribeMethodMailto => 'Email';

  @override
  String get unsubscribeMethodNone => 'No link';

  @override
  String reviewStickySelectedCount(int count) {
    return '$count to unsubscribe';
  }

  @override
  String reviewStickyKeptCount(int count) {
    return '$count kept';
  }

  @override
  String get reviewStickyClearLabel => 'Clear';

  @override
  String reviewStickyProceedLabel(int count) {
    return 'Unsubscribe ($count)';
  }

  @override
  String get reviewFilteredEmptyTitle => 'No matching senders';

  @override
  String get reviewFilteredEmptyBody =>
      'Try another search term or switch to a different category tab.';

  @override
  String get reviewClearFiltersButton => 'Clear filters';

  @override
  String get reviewLoadingLabel =>
      'Scanning headers and grouping senders on your device';

  @override
  String get reviewScanInboxButton => 'Scan inbox';

  @override
  String get reviewViewSummaryButton => 'Summary';

  @override
  String get reviewDeleteSenderTooltip => 'Delete my account';

  @override
  String get reviewSenderStillReceivingLabel => 'Still receiving';

  @override
  String get reviewScanCancelButton => 'Cancel';

  @override
  String reviewScanProgressLabel(int fetched, int total) {
    return 'Scanned $fetched of $total messages';
  }

  @override
  String reviewScanProgressIndeterminate(int fetched) {
    return 'Scanned $fetched messages…';
  }

  @override
  String get reviewScanConnectPrompt =>
      'Connect a mailbox on the Connect tab to enable scanning.';

  @override
  String get reviewEmptyNoResultsTitle => 'No subscriptions or mail found';

  @override
  String get reviewEmptyNoResultsBody =>
      'We scanned your recent inbox headers and didn\'t find any recurring senders or mailing lists yet.';

  @override
  String get reviewMemoryOnlyNotice =>
      'Set a device passcode so results can be saved between launches.';

  @override
  String unsubConfirmTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count senders',
      one: '1 sender',
    );
    return 'Unsubscribe from $_temp0?';
  }

  @override
  String unsubConfirmMethodSummary(
      int oneClick, int link, int email, int none) {
    return 'One-click: $oneClick · Web link: $link · Email: $email · No option: $none';
  }

  @override
  String get unsubConfirmNothingDeleted =>
      'Nothing is deleted from your mailbox. Off My List asks each sender to stop, using the unsubscribe option in your latest email from them.';

  @override
  String get unsubConfirmLinkNote =>
      'Web links and emails open one at a time when you tap them.';

  @override
  String get unsubConfirmCancel => 'Cancel';

  @override
  String unsubConfirmProceed(int count) {
    return 'Unsubscribe from $count';
  }

  @override
  String get unsubResultsTitle => 'Unsubscribe results';

  @override
  String unsubResultsSummary(int requested, int opened, int attention) {
    return 'Requested: $requested · Opened: $opened · Needs attention: $attention';
  }

  @override
  String get unsubResultsHonestNote =>
      'Requested means the sender received your request. Most stop within a few days; scan again later to see who is still emailing.';

  @override
  String get unsubResultsDone => 'Done';

  @override
  String get unsubStatusPending => 'Pending';

  @override
  String get unsubStatusWaiting => 'Waiting for you';

  @override
  String get unsubStatusRequested => 'Requested';

  @override
  String get unsubStatusOpenedLink => 'Opened link';

  @override
  String get unsubStatusOpenedEmail => 'Email opened';

  @override
  String get unsubStatusNeedsAttention => 'Needs attention';

  @override
  String get unsubStatusStillReceiving => 'Still receiving';

  @override
  String unsubStatusWithDate(String status, String date) {
    return '$status · $date';
  }

  @override
  String unsubOpenLinkButton(String host) {
    return 'Open page on $host';
  }

  @override
  String unsubOpenEmailButton(String host) {
    return 'Open email to $host';
  }

  @override
  String get unsubRetryButton => 'Retry';

  @override
  String get unsubReasonHeadersUnavailable =>
      'Couldn\'t read your latest email from this sender. Check your connection, then retry.';

  @override
  String get unsubReasonNoOption =>
      'Their latest email has no unsubscribe option.';

  @override
  String unsubReasonServerRejected(int code) {
    return 'The sender\'s server refused the request (HTTP $code).';
  }

  @override
  String get unsubReasonServerRejectedNoCode =>
      'The sender\'s server refused the request.';

  @override
  String get unsubReasonNoResponse =>
      'The sender\'s server didn\'t respond. Try again later.';

  @override
  String get unsubReasonTooManyRedirects =>
      'The request was redirected too many times.';

  @override
  String get unsubReasonInsecure =>
      'The unsubscribe link isn\'t secure (not HTTPS), so it wasn\'t used.';

  @override
  String get unsubReasonCouldNotOpen => 'Couldn\'t open it on this device.';

  @override
  String get stillReceivingTitle => 'Still receiving';

  @override
  String get stillReceivingBody =>
      'These senders emailed you after you asked them to stop.';

  @override
  String get stillReceivingEmpty =>
      'No sender has emailed you after a request. Scan again in a few days to check.';

  @override
  String get stillReceivingRescan => 'Scan again';

  @override
  String stillReceivingDetail(String requested, String last) {
    return 'Requested $requested · last email $last';
  }

  @override
  String get stillReceivingTryAgain => 'Unsubscribe again';

  @override
  String get stillReceivingSenderStatus => 'Unsubscribe status';

  @override
  String get stillReceivingNoRequestYet =>
      'You haven\'t unsubscribed from this sender yet.';

  @override
  String get reviewErrorNoCredentialsTitle => 'No mailbox connected';

  @override
  String get reviewErrorScanFailedTitle => 'The scan didn\'t finish';

  @override
  String get reviewErrorScanFailedBody =>
      'Something went wrong while scanning on your device. Please try again.';

  @override
  String get reviewErrorLoadFailedTitle => 'Couldn\'t open saved results';

  @override
  String get reviewErrorLoadFailedBody =>
      'Your saved scan results couldn\'t be read. Scanning again rebuilds them.';

  @override
  String get reviewErrorOfflineTitle => 'You appear to be offline';

  @override
  String get reviewErrorOfflineBody =>
      'Check your Wi-Fi or cellular connection, then try scanning again.';

  @override
  String get reviewErrorAuthFailedTitle => 'App password expired or rejected';

  @override
  String get reviewErrorAuthFailedBody =>
      'Your mail provider rejected sign-in. Open the Connect tab to create a new app password and reconnect.';

  @override
  String get reviewReconnectButton => 'Reconnect account';

  @override
  String get reviewScanCancelledNotice =>
      'Scan cancelled. No changes were saved.';

  @override
  String get reviewRescanButton => 'Scan again';

  @override
  String deletePanelTitle(String platform) {
    return 'Delete your $platform account';
  }

  @override
  String get deletePanelGenericTitle => 'Delete an account';

  @override
  String get deletePanelLoading => 'Loading deletion guides…';

  @override
  String get deletePanelUnverified => 'Not yet verified';

  @override
  String get deletePanelUnverifiedBody =>
      'A person hasn\'t checked these steps yet. If anything differs, follow the platform\'s own help pages.';

  @override
  String deletePanelDifficulty(String level) {
    return 'Difficulty: $level';
  }

  @override
  String get deleteDifficultyEasy => 'Easy';

  @override
  String get deleteDifficultyMedium => 'Medium';

  @override
  String get deleteDifficultyHard => 'Hard';

  @override
  String get deleteDifficultyContactSupport => 'Contact support';

  @override
  String get deletePanelWarningsTitle => 'Before you delete';

  @override
  String get deleteWarningExport =>
      'Download a copy of your data first. Deleting an account usually can\'t be undone.';

  @override
  String get deleteWarningSubscriptions =>
      'Cancel paid subscriptions first. Deleting the account may not stop billing.';

  @override
  String get deletePanelStepsTitle => 'Steps';

  @override
  String deletePanelOpenOfficial(String host) {
    return 'Open official page ($host)';
  }

  @override
  String deletePanelLastVerified(String date) {
    return 'Last verified $date';
  }

  @override
  String deletePanelDrafted(String date) {
    return 'Drafted $date';
  }

  @override
  String get deletePanelReportOutdated => 'Report outdated guide';

  @override
  String deletePanelNoGuideTitle(String domain) {
    return 'No guide for $domain yet';
  }

  @override
  String get deletePanelGenericStepsTitle => 'General steps';

  @override
  String get deleteGenericStep1 =>
      'Sign in to your account on the company\'s website or app.';

  @override
  String get deleteGenericStep2 =>
      'Look in account, privacy or security settings for an option to close or delete the account.';

  @override
  String get deleteGenericStep3 =>
      'If there isn\'t one, send the company the data-erasure request below from the email address you use with them.';

  @override
  String get deleteGenericStep4 => 'Keep the confirmation you receive.';

  @override
  String get deletePanelTemplateTitle =>
      'Data-erasure request (GDPR / India DPDP)';

  @override
  String get deletePanelTemplateHint =>
      'Copy it, fill in the parts in [brackets] and send it from your own email to the company\'s privacy or support address. Off My List doesn\'t send it and doesn\'t add any of your details.';

  @override
  String get deletePanelCopyTemplate => 'Copy request';

  @override
  String get deletePanelCopied => 'Copied. Paste it into a new email.';

  @override
  String deletePanelSuggestGuide(String domain) {
    return 'Suggest a guide for $domain';
  }

  @override
  String get deletePanelAllGuidesTitle => 'Guides';

  @override
  String get deletePanelNotListed => 'Platform not listed?';

  @override
  String get deletePanelBackToList => 'All guides';

  @override
  String get deletePanelNote => 'Note';

  @override
  String get erasureTemplateSubject => 'Request to delete my personal data';

  @override
  String erasureTemplateBody(String company) {
    return 'Hello $company team,\n\nI am asking you to close my account and erase all personal data you hold about me, under Article 17 of the EU General Data Protection Regulation (GDPR) and, where it applies, Section 12 of India\'s Digital Personal Data Protection Act, 2023.\n\nThe email address registered with my account is: [your email address]\n\nPlease confirm in writing once my account and personal data have been deleted. If you need anything to verify my identity, please tell me what you need. Under the GDPR, please respond within one month.\n\nThank you,\n[your name]';
  }
}
