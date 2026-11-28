import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Bottom navigation label for the Connect tab.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get navConnectLabel;

  /// Bottom navigation label for the Review tab.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get navReviewLabel;

  /// Bottom navigation label for the Finish tab.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get navFinishLabel;

  /// Heading on the Connect screen.
  ///
  /// In en, this message translates to:
  /// **'Connect a Mailbox'**
  String get connectPlaceholderTitle;

  /// Body description on the Connect screen.
  ///
  /// In en, this message translates to:
  /// **'Pick your email provider or enter your email address below. All credentials stay in device secure storage.'**
  String get connectPlaceholderBody;

  /// Heading on the Review placeholder screen.
  ///
  /// In en, this message translates to:
  /// **'Review Senders'**
  String get reviewPlaceholderTitle;

  /// Body description on the Review placeholder screen.
  ///
  /// In en, this message translates to:
  /// **'Grouped newsletters, noise score, unsubscribe actions, and account-deletion guides will appear here after scanning.'**
  String get reviewPlaceholderBody;

  /// Heading on the Finish screen.
  ///
  /// In en, this message translates to:
  /// **'Finish & Clean Up'**
  String get finishPlaceholderTitle;

  /// Body description on the Finish screen.
  ///
  /// In en, this message translates to:
  /// **'Remove your provider app password and wipe local app data when you are done.'**
  String get finishPlaceholderBody;

  /// Short privacy reassurance banner label.
  ///
  /// In en, this message translates to:
  /// **'100% On-Device & Read-Only'**
  String get privacyBadgeLabel;

  /// Label for optional email field on provider tiles screen.
  ///
  /// In en, this message translates to:
  /// **'Email address (optional)'**
  String get connectEmailLabel;

  /// Placeholder text for optional email field.
  ///
  /// In en, this message translates to:
  /// **'name@example.com'**
  String get connectEmailHint;

  /// Helper label shown when a domain matches a provider.
  ///
  /// In en, this message translates to:
  /// **'Detected {providerName} from your email domain.'**
  String connectMatchedProviderHint(String providerName);

  /// Button label opening the plain-language privacy bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Why do I need this?'**
  String get connectWhyNeedThisLabel;

  /// Title inside the Why do I need this bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Why use an app password?'**
  String get connectPrivacySheetTitle;

  /// First paragraph inside the Why do I need this bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'An app password is a separate, revocable passcode just for {appName}. You never share your main email password.'**
  String connectPrivacySheetBody1(String appName);

  /// Second paragraph inside the Why do I need this bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'{appName} connects straight from your phone using read-only IMAP (EXAMINE and BODY.PEEK). It never marks mail as read, deletes messages, or sends mail.'**
  String connectPrivacySheetBody2(String appName);

  /// Third paragraph inside the Why do I need this bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Your app password stays inside your device Keychain or Keystore, is never uploaded or logged, and can be revoked on your provider\'s security page anytime.'**
  String get connectPrivacySheetBody3;

  /// Close button inside the Why do I need this bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get connectPrivacySheetClose;

  /// Title for disabled future providers tile.
  ///
  /// In en, this message translates to:
  /// **'More coming soon'**
  String get connectMoreComingSoonTitle;

  /// Subtitle for disabled future providers tile.
  ///
  /// In en, this message translates to:
  /// **'Outlook, Custom IMAP & Fastmail support planned'**
  String get connectMoreComingSoonSubtitle;

  /// Primary CTA button on provider tiles screen.
  ///
  /// In en, this message translates to:
  /// **'Start setup'**
  String get connectStartSetupButton;

  /// Hint shown when no provider tile is selected yet.
  ///
  /// In en, this message translates to:
  /// **'Choose a provider above to begin.'**
  String get connectSelectProviderPrompt;

  /// Step progress indicator label.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String wizardStepCounter(int current, int total);

  /// Back navigation button label in setup wizard.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get wizardBackLabel;

  /// Next step button label in setup wizard.
  ///
  /// In en, this message translates to:
  /// **'Done, next'**
  String get wizardDoneNextLabel;

  /// Message shown when launching an in-app browser tab fails.
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser tab. Please open the provider security page manually.'**
  String get wizardOpenBrowserFailed;

  /// Email field label on final wizard input step.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get wizardInputEmailLabel;

  /// Email field hint on final wizard input step.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get wizardInputEmailHint;

  /// Validation error when email is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address before testing.'**
  String get wizardInputEmailRequired;

  /// Validation error shown on entry when email format is invalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address (for example, name@example.com).'**
  String get wizardInputEmailInvalid;

  /// Read-only summary line above the password field showing the email being used.
  ///
  /// In en, this message translates to:
  /// **'Signing in as {email}'**
  String wizardSigningInAs(String email);

  /// Link button label beside the read-only email line returning to the email field.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get wizardEditEmailLabel;

  /// Gentle non-blocking hint when email domain does not match the selected provider.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t look like {article} {providerName} address. Is that right?'**
  String wizardEmailDomainMismatchHint(String article, String providerName);

  /// App password field label on final wizard input step.
  ///
  /// In en, this message translates to:
  /// **'App password'**
  String get wizardInputPasswordLabel;

  /// App password field hint on final wizard input step.
  ///
  /// In en, this message translates to:
  /// **'Paste generated app password'**
  String get wizardInputPasswordHint;

  /// Validation error when app password is empty.
  ///
  /// In en, this message translates to:
  /// **'Paste or enter your app password before testing.'**
  String get wizardInputPasswordRequired;

  /// Paste button label for app password field.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get wizardPasteLabel;

  /// Message when clipboard is empty on Paste.
  ///
  /// In en, this message translates to:
  /// **'Clipboard does not contain any text to paste.'**
  String get wizardPasteEmptyNotice;

  /// Semantic label to reveal obscured password.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get wizardShowPasswordLabel;

  /// Semantic label to obscure password.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get wizardHidePasswordLabel;

  /// Prompt offering to clear the clipboard after pasting.
  ///
  /// In en, this message translates to:
  /// **'Your app password was pasted from the clipboard.'**
  String get wizardClearClipboardPrompt;

  /// Button label to clear clipboard contents.
  ///
  /// In en, this message translates to:
  /// **'Clear clipboard'**
  String get wizardClearClipboardButton;

  /// Confirmation message after clearing clipboard.
  ///
  /// In en, this message translates to:
  /// **'Clipboard cleared.'**
  String get wizardClipboardCleared;

  /// Primary button label to verify IMAP connection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get wizardTestConnectionLabel;

  /// Loading button label while IMAP connection is tested.
  ///
  /// In en, this message translates to:
  /// **'Testing connection…'**
  String get wizardTestingConnectionLabel;

  /// Heading shown when IMAP connection succeeds.
  ///
  /// In en, this message translates to:
  /// **'Connected to {providerName}'**
  String wizardSuccessTitle(String providerName);

  /// Body shown after successful IMAP connection test.
  ///
  /// In en, this message translates to:
  /// **'Read-only IMAP verified. Your app password is stored securely on this device only.'**
  String get wizardSuccessBody;

  /// Button label taking user to Review tab after connecting.
  ///
  /// In en, this message translates to:
  /// **'Continue to Review'**
  String get wizardGoToReviewLabel;

  /// Friendly auth failure message for Gmail/Yahoo/other providers.
  ///
  /// In en, this message translates to:
  /// **'Sign-in was rejected. Check that the email address is spelled correctly, that you pasted the newly generated app password (not your main account password), and that 2-Step Verification is on.'**
  String get errorAuthFailedGeneral;

  /// Friendly auth failure message tailored for iCloud.
  ///
  /// In en, this message translates to:
  /// **'Apple rejected sign-in after trying both your iCloud username and full address. Check that your email address is spelled correctly, two-factor authentication is on, and your app-specific password keeps its dashes.'**
  String get errorAuthFailedIcloud;

  /// Friendly network error message.
  ///
  /// In en, this message translates to:
  /// **'Could not reach {host}. Check your Wi-Fi or cellular connection and try again.'**
  String errorNetwork(String host);

  /// Friendly timeout error message.
  ///
  /// In en, this message translates to:
  /// **'The mail server took too long to respond. Check your connection or VPN and try again.'**
  String get errorTimeout;

  /// Friendly TLS error message.
  ///
  /// In en, this message translates to:
  /// **'Could not verify a secure encrypted connection to the mail server. Check your device date/time or network proxy.'**
  String get errorTls;

  /// Friendly server rejection error message.
  ///
  /// In en, this message translates to:
  /// **'The mail server refused read-only mailbox access. Check that IMAP access is turned on in your provider settings, then try again.'**
  String get errorServerRejected;

  /// Friendly error when IMAP host configuration is missing.
  ///
  /// In en, this message translates to:
  /// **'Missing mail server configuration for this provider. Please re-select your provider.'**
  String get errorConnectionMissingHost;

  /// Fallback error message for unexpected connection failures.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while testing your connection. Please double-check your details and try again.'**
  String get errorGeneric;

  /// Heading for FinishCleanupTile section.
  ///
  /// In en, this message translates to:
  /// **'Revoke your app password'**
  String get finishRevokeSectionTitle;

  /// Label for selecting provider cleanup instructions.
  ///
  /// In en, this message translates to:
  /// **'Provider guide'**
  String get finishProviderPickerLabel;

  /// Metadata showing when the guide links were verified.
  ///
  /// In en, this message translates to:
  /// **'Guide verified {date}'**
  String finishLastVerified(String date);

  /// Button label to clear stored credentials and local sync data.
  ///
  /// In en, this message translates to:
  /// **'Wipe local credentials & data'**
  String get finishWipeButtonLabel;

  /// Confirmation message after local wipe completes.
  ///
  /// In en, this message translates to:
  /// **'All local credentials and cached data were removed from this device.'**
  String get finishWipeSuccessMessage;

  /// Notice when guides loaded from bundled copy.
  ///
  /// In en, this message translates to:
  /// **'Showing built-in offline guides.'**
  String get guideLoadErrorFallback;

  /// Reassurance badge on the free post-scan summary screen.
  ///
  /// In en, this message translates to:
  /// **'Free Scan Summary'**
  String get scanSummaryBadge;

  /// Heading on the free post-scan summary screen.
  ///
  /// In en, this message translates to:
  /// **'Your Inbox Snapshot'**
  String get scanSummaryTitle;

  /// Subtitle on the free post-scan summary screen.
  ///
  /// In en, this message translates to:
  /// **'Analyzed locally on your device. This summary is always free.'**
  String get scanSummarySubtitle;

  /// Label for total subscriptions found metric card.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions found'**
  String get scanSummarySubscriptionsFound;

  /// Label for estimated monthly emails metric card.
  ///
  /// In en, this message translates to:
  /// **'Est. emails / month'**
  String get scanSummaryMonthlyEmails;

  /// Label for inbox Noise Score metric card.
  ///
  /// In en, this message translates to:
  /// **'Noise Score'**
  String get scanSummaryNoiseScore;

  /// Section title above the top 5 senders list.
  ///
  /// In en, this message translates to:
  /// **'Top 5 noisiest senders'**
  String get scanSummaryTopSendersHeading;

  /// Primary CTA button moving from Scan Summary into Review dashboard.
  ///
  /// In en, this message translates to:
  /// **'Review and unsubscribe'**
  String get scanSummaryReviewCta;

  /// Summary card label for Noise Score on Review dashboard.
  ///
  /// In en, this message translates to:
  /// **'Noise Score'**
  String get reviewSummaryNoiseLabel;

  /// Summary card label for total senders found on Review dashboard.
  ///
  /// In en, this message translates to:
  /// **'Senders found'**
  String get reviewSummarySendersLabel;

  /// Summary card label for monthly email volume on Review dashboard.
  ///
  /// In en, this message translates to:
  /// **'Emails / month'**
  String get reviewSummaryMonthlyLabel;

  /// Noise level band label for scores 0-24.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get reviewNoiseCalm;

  /// Noise level band label for scores 25-49.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get reviewNoiseModerate;

  /// Noise level band label for scores 50-74.
  ///
  /// In en, this message translates to:
  /// **'Noisy'**
  String get reviewNoiseNoisy;

  /// Noise level band label for scores 75-100.
  ///
  /// In en, this message translates to:
  /// **'Overwhelming'**
  String get reviewNoiseOverwhelming;

  /// Prominent entry button/card title for Still receiving (Step 6).
  ///
  /// In en, this message translates to:
  /// **'Still receiving'**
  String get reviewStillReceivingTitle;

  /// Prominent entry card subtitle for Still receiving.
  ///
  /// In en, this message translates to:
  /// **'Spot senders that keep emailing after you unsubscribed'**
  String get reviewStillReceivingSubtitle;

  /// Prominent entry button/card title for Delete my account guides (Step 7).
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get reviewDeleteAccountTitle;

  /// Prominent entry card subtitle for Delete my account.
  ///
  /// In en, this message translates to:
  /// **'Open step-by-step account-deletion guides'**
  String get reviewDeleteAccountSubtitle;

  /// Notice shown when tapping placeholder entry points before Steps 6-8.
  ///
  /// In en, this message translates to:
  /// **'{featureName} opens in a later step.'**
  String reviewComingSoonNotice(String featureName);

  /// Tab label showing all sender categories.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get reviewCategoryAll;

  /// Sender category label for newsletters.
  ///
  /// In en, this message translates to:
  /// **'Newsletters'**
  String get categoryNewsletters;

  /// Sender category label for promotions.
  ///
  /// In en, this message translates to:
  /// **'Promotions'**
  String get categoryPromotions;

  /// Sender category label for social notifications.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get categorySocial;

  /// Sender category label for job alerts.
  ///
  /// In en, this message translates to:
  /// **'Job Alerts'**
  String get categoryJobAlerts;

  /// Sender category label for finance & receipts.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get categoryFinance;

  /// Sender category label for travel & itineraries.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get categoryTravel;

  /// Sender category label for product updates.
  ///
  /// In en, this message translates to:
  /// **'Product Updates'**
  String get categoryProductUpdates;

  /// Sender category label for forums & mailing lists.
  ///
  /// In en, this message translates to:
  /// **'Forums'**
  String get categoryForums;

  /// Sender category label for uncategorized senders.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// Semantic and accessibility label for sender search field.
  ///
  /// In en, this message translates to:
  /// **'Search senders'**
  String get reviewSearchLabel;

  /// Hint text inside sender search field.
  ///
  /// In en, this message translates to:
  /// **'Search senders, domains, or lists'**
  String get reviewSearchHint;

  /// Tooltip and semantic label for clearing search text.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get reviewClearSearchLabel;

  /// Label for sender list sort menu.
  ///
  /// In en, this message translates to:
  /// **'Sort senders'**
  String get reviewSortLabel;

  /// Sort option ordering by highest noise contribution.
  ///
  /// In en, this message translates to:
  /// **'Noisiest first'**
  String get sortNoisiest;

  /// Sort option ordering by highest message count.
  ///
  /// In en, this message translates to:
  /// **'Most emails'**
  String get sortMostMessages;

  /// Sort option ordering by monthly email rate.
  ///
  /// In en, this message translates to:
  /// **'Highest / month'**
  String get sortHighestFrequency;

  /// Sort option ordering by most recently received message.
  ///
  /// In en, this message translates to:
  /// **'Most recent'**
  String get sortMostRecent;

  /// Sort option ordering alphabetically.
  ///
  /// In en, this message translates to:
  /// **'Name A–Z'**
  String get sortAlphabetical;

  /// Prompt encouraging user to keep 1-2 favourites per category.
  ///
  /// In en, this message translates to:
  /// **'Keep 1–2 favourites in {category}'**
  String reviewKeepPromptHeadline(String category);

  /// Helper text when zero favourites are kept in the active category.
  ///
  /// In en, this message translates to:
  /// **'Pick 1–2 senders you truly enjoy reading, then bulk-select the rest to unsubscribe.'**
  String get reviewKeepPromptBodyZero;

  /// Helper text when 1-2 favourites are kept in the active category.
  ///
  /// In en, this message translates to:
  /// **'Keeping {keptCount, plural, =1{1 favourite} other{{keptCount} favourites}}. Ready to select the remaining {restCount} to unsubscribe.'**
  String reviewKeepPromptBodySome(int keptCount, int restCount);

  /// Helper text when more than 2 favourites are kept.
  ///
  /// In en, this message translates to:
  /// **'Keeping {keptCount} favourites (recommended: 1–2). You can still select the rest.'**
  String reviewKeepPromptBodyMany(int keptCount);

  /// One-line hint on the All tab; the keep-favourites card appears per category.
  ///
  /// In en, this message translates to:
  /// **'Open a category tab to keep 1–2 favourites and select the rest to unsubscribe.'**
  String get reviewKeepPromptPickCategory;

  /// Button label bulk-selecting remaining non-kept senders to unsubscribe.
  ///
  /// In en, this message translates to:
  /// **'Bulk-select rest ({count})'**
  String reviewBulkSelectRestLabel(int count);

  /// Selection toggle label marking a sender as kept favourite.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get reviewKeepButtonLabel;

  /// Selection toggle label marking a sender to unsubscribe.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe'**
  String get reviewUnsubscribeButtonLabel;

  /// Heading for category override picker sheet.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get reviewEditCategoryTitle;

  /// Option clearing local user category override.
  ///
  /// In en, this message translates to:
  /// **'Reset to detected ({category})'**
  String reviewEditCategoryReset(String category);

  /// Message volume badge for a sender.
  ///
  /// In en, this message translates to:
  /// **'{count} emails'**
  String reviewSenderVolume(int count);

  /// Estimated monthly frequency badge for a sender.
  ///
  /// In en, this message translates to:
  /// **'{rate}/mo'**
  String reviewSenderFrequency(String rate);

  /// Last seen date label for a sender.
  ///
  /// In en, this message translates to:
  /// **'Last: {date}'**
  String reviewSenderLastSeen(String date);

  /// Label for RFC 8058 one-click unsubscribe.
  ///
  /// In en, this message translates to:
  /// **'One-click'**
  String get unsubscribeMethodOneClick;

  /// Label for HTTPS link unsubscribe.
  ///
  /// In en, this message translates to:
  /// **'Web link'**
  String get unsubscribeMethodHttps;

  /// Label for mailto unsubscribe.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get unsubscribeMethodMailto;

  /// Label when no List-Unsubscribe header exists.
  ///
  /// In en, this message translates to:
  /// **'No link'**
  String get unsubscribeMethodNone;

  /// Sticky bar count of senders selected to unsubscribe.
  ///
  /// In en, this message translates to:
  /// **'{count} to unsubscribe'**
  String reviewStickySelectedCount(int count);

  /// Sticky bar count of kept favourite senders.
  ///
  /// In en, this message translates to:
  /// **'{count} kept'**
  String reviewStickyKeptCount(int count);

  /// Sticky bar button clearing unsubscribe selection.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get reviewStickyClearLabel;

  /// Sticky bar primary button showing selected unsubscribe count.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe ({count})'**
  String reviewStickyProceedLabel(int count);

  /// Empty state heading when active category/search returns 0 senders.
  ///
  /// In en, this message translates to:
  /// **'No matching senders'**
  String get reviewFilteredEmptyTitle;

  /// Empty state body when filters match 0 senders.
  ///
  /// In en, this message translates to:
  /// **'Try another search term or switch to a different category tab.'**
  String get reviewFilteredEmptyBody;

  /// Button clearing active search query and category filter.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get reviewClearFiltersButton;

  /// Screen reader announcement and heading during scan/loading skeleton state.
  ///
  /// In en, this message translates to:
  /// **'Scanning headers and grouping senders on your device'**
  String get reviewLoadingLabel;

  /// Button starting an inbox header scan from empty state.
  ///
  /// In en, this message translates to:
  /// **'Scan inbox'**
  String get reviewScanInboxButton;

  /// Button opening the free Scan Summary view.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get reviewViewSummaryButton;

  /// Action label on sender card opening Step 7 deletion guide.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get reviewDeleteSenderTooltip;

  /// Action label on sender card opening Step 6 still receiving tracking.
  ///
  /// In en, this message translates to:
  /// **'Still receiving'**
  String get reviewSenderStillReceivingLabel;

  /// Button cancelling an in-progress inbox header scan.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get reviewScanCancelButton;

  /// Determinate progress label during IMAP header scanning.
  ///
  /// In en, this message translates to:
  /// **'Scanned {fetched} of {total} messages'**
  String reviewScanProgressLabel(int fetched, int total);

  /// Progress label during IMAP header scanning when total is unknown.
  ///
  /// In en, this message translates to:
  /// **'Scanned {fetched} messages…'**
  String reviewScanProgressIndeterminate(int fetched);

  /// Helper text shown when Scan button is disabled due to missing credentials.
  ///
  /// In en, this message translates to:
  /// **'Connect a mailbox on the Connect tab to enable scanning.'**
  String get reviewScanConnectPrompt;

  /// Friendly title when an inbox scan completes with zero senders.
  ///
  /// In en, this message translates to:
  /// **'No subscriptions or mail found'**
  String get reviewEmptyNoResultsTitle;

  /// Friendly explanation when an inbox scan completes with zero senders.
  ///
  /// In en, this message translates to:
  /// **'We scanned your recent inbox headers and didn\'t find any recurring senders or mailing lists yet.'**
  String get reviewEmptyNoResultsBody;

  /// Shown when results are kept for this session only because the device cannot protect them on disk.
  ///
  /// In en, this message translates to:
  /// **'Set a device passcode so results can be saved between launches.'**
  String get reviewMemoryOnlyNotice;

  /// Title of the confirmation sheet.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe from {count, plural, =1{1 sender} other{{count} senders}}?'**
  String unsubConfirmTitle(int count);

  /// Counts per method in the confirmation sheet.
  ///
  /// In en, this message translates to:
  /// **'One-click: {oneClick} · Web link: {link} · Email: {email} · No option: {none}'**
  String unsubConfirmMethodSummary(int oneClick, int link, int email, int none);

  /// Reassurance on the confirmation sheet.
  ///
  /// In en, this message translates to:
  /// **'Nothing is deleted from your mailbox. {appName} asks each sender to stop, using the unsubscribe option in your latest email from them.'**
  String unsubConfirmNothingDeleted(String appName);

  /// Explains that links and emails need a tap.
  ///
  /// In en, this message translates to:
  /// **'Web links and emails open one at a time when you tap them.'**
  String get unsubConfirmLinkNote;

  /// Cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get unsubConfirmCancel;

  /// Confirm button.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe from {count}'**
  String unsubConfirmProceed(int count);

  /// Title of the results page.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe results'**
  String get unsubResultsTitle;

  /// Summary counts on the results page.
  ///
  /// In en, this message translates to:
  /// **'Requested: {requested} · Opened: {opened} · Needs attention: {attention}'**
  String unsubResultsSummary(int requested, int opened, int attention);

  /// Explains what Requested means.
  ///
  /// In en, this message translates to:
  /// **'Requested means the sender received your request. Most stop within a few days; scan again later to see who is still emailing.'**
  String get unsubResultsHonestNote;

  /// Closes the results page.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get unsubResultsDone;

  /// Status label.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get unsubStatusPending;

  /// Status when a link or email is ready to open.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you'**
  String get unsubStatusWaiting;

  /// Status label: one-click request accepted (not done).
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get unsubStatusRequested;

  /// Status label after opening the unsubscribe page.
  ///
  /// In en, this message translates to:
  /// **'Opened link'**
  String get unsubStatusOpenedLink;

  /// Status label after opening the prefilled email.
  ///
  /// In en, this message translates to:
  /// **'Email opened'**
  String get unsubStatusOpenedEmail;

  /// Status label.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get unsubStatusNeedsAttention;

  /// Status label: mail arrived after the request.
  ///
  /// In en, this message translates to:
  /// **'Still receiving'**
  String get unsubStatusStillReceiving;

  /// Status with its date.
  ///
  /// In en, this message translates to:
  /// **'{status} · {date}'**
  String unsubStatusWithDate(String status, String date);

  /// Opens the unsubscribe page; shows only the host.
  ///
  /// In en, this message translates to:
  /// **'Open page on {host}'**
  String unsubOpenLinkButton(String host);

  /// Opens the prefilled email; shows only the mail domain.
  ///
  /// In en, this message translates to:
  /// **'Open email to {host}'**
  String unsubOpenEmailButton(String host);

  /// Retry one sender.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get unsubRetryButton;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read your latest email from this sender. Check your connection, then retry.'**
  String get unsubReasonHeadersUnavailable;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'Their latest email has no unsubscribe option.'**
  String get unsubReasonNoOption;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'The sender\'s server refused the request (HTTP {code}).'**
  String unsubReasonServerRejected(int code);

  /// Needs-attention reason without a status code.
  ///
  /// In en, this message translates to:
  /// **'The sender\'s server refused the request.'**
  String get unsubReasonServerRejectedNoCode;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'The sender\'s server didn\'t respond. Try again later.'**
  String get unsubReasonNoResponse;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'The request was redirected too many times.'**
  String get unsubReasonTooManyRedirects;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'The unsubscribe link isn\'t secure (not HTTPS), so it wasn\'t used.'**
  String get unsubReasonInsecure;

  /// Needs-attention reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open it on this device.'**
  String get unsubReasonCouldNotOpen;

  /// Title of the Still receiving view.
  ///
  /// In en, this message translates to:
  /// **'Still receiving'**
  String get stillReceivingTitle;

  /// Explanation in the Still receiving view.
  ///
  /// In en, this message translates to:
  /// **'These senders emailed you after you asked them to stop.'**
  String get stillReceivingBody;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No sender has emailed you after a request. Scan again in a few days to check.'**
  String get stillReceivingEmpty;

  /// Runs a new scan to update Still receiving.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get stillReceivingRescan;

  /// Request and last email dates.
  ///
  /// In en, this message translates to:
  /// **'Requested {requested} · last email {last}'**
  String stillReceivingDetail(String requested, String last);

  /// Selects the sender to unsubscribe again.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe again'**
  String get stillReceivingTryAgain;

  /// Heading for one sender's status.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe status'**
  String get stillReceivingSenderStatus;

  /// Sender has no request.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t unsubscribed from this sender yet.'**
  String get stillReceivingNoRequestYet;

  /// Title when a scan starts but no app password is stored on the device.
  ///
  /// In en, this message translates to:
  /// **'No mailbox connected'**
  String get reviewErrorNoCredentialsTitle;

  /// Title for an unexpected error while scanning headers on the device.
  ///
  /// In en, this message translates to:
  /// **'The scan didn\'t finish'**
  String get reviewErrorScanFailedTitle;

  /// Body for an unexpected error while scanning headers on the device.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while scanning on your device. Please try again.'**
  String get reviewErrorScanFailedBody;

  /// Title when previously saved scan results cannot be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open saved results'**
  String get reviewErrorLoadFailedTitle;

  /// Body when previously saved scan results cannot be read.
  ///
  /// In en, this message translates to:
  /// **'Your saved scan results couldn\'t be read. Scanning again rebuilds them.'**
  String get reviewErrorLoadFailedBody;

  /// Friendly title when scan fails due to network or timeout error.
  ///
  /// In en, this message translates to:
  /// **'You appear to be offline'**
  String get reviewErrorOfflineTitle;

  /// Friendly body when scan fails due to network or timeout error.
  ///
  /// In en, this message translates to:
  /// **'Check your Wi-Fi or cellular connection, then try scanning again.'**
  String get reviewErrorOfflineBody;

  /// Friendly title when provider rejects credentials during scan.
  ///
  /// In en, this message translates to:
  /// **'App password expired or rejected'**
  String get reviewErrorAuthFailedTitle;

  /// Friendly body when provider rejects credentials during scan.
  ///
  /// In en, this message translates to:
  /// **'Your mail provider rejected sign-in. Open the Connect tab to create a new app password and reconnect.'**
  String get reviewErrorAuthFailedBody;

  /// Button returning to Connect tab when app password expired or was rejected.
  ///
  /// In en, this message translates to:
  /// **'Reconnect account'**
  String get reviewReconnectButton;

  /// Friendly status notice after user cancels an in-progress scan.
  ///
  /// In en, this message translates to:
  /// **'Scan cancelled. No changes were saved.'**
  String get reviewScanCancelledNotice;

  /// Button label to re-run inbox header scan.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get reviewRescanButton;

  /// Delete-account panel title.
  ///
  /// In en, this message translates to:
  /// **'Delete your {platform} account'**
  String deletePanelTitle(String platform);

  /// Panel title when no sender is chosen.
  ///
  /// In en, this message translates to:
  /// **'Delete an account'**
  String get deletePanelGenericTitle;

  /// Shown while guides load.
  ///
  /// In en, this message translates to:
  /// **'Loading deletion guides…'**
  String get deletePanelLoading;

  /// Label on guides a person has not checked yet.
  ///
  /// In en, this message translates to:
  /// **'Not yet verified'**
  String get deletePanelUnverified;

  /// Explains the Not yet verified label.
  ///
  /// In en, this message translates to:
  /// **'A person hasn\'t checked these steps yet. If anything differs, follow the platform\'s own help pages.'**
  String get deletePanelUnverifiedBody;

  /// Difficulty label.
  ///
  /// In en, this message translates to:
  /// **'Difficulty: {level}'**
  String deletePanelDifficulty(String level);

  /// Difficulty.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get deleteDifficultyEasy;

  /// Difficulty.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get deleteDifficultyMedium;

  /// Difficulty.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get deleteDifficultyHard;

  /// Difficulty: no confirmed self-service page.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get deleteDifficultyContactSupport;

  /// Warnings heading.
  ///
  /// In en, this message translates to:
  /// **'Before you delete'**
  String get deletePanelWarningsTitle;

  /// Warning.
  ///
  /// In en, this message translates to:
  /// **'Download a copy of your data first. Deleting an account usually can\'t be undone.'**
  String get deleteWarningExport;

  /// Warning.
  ///
  /// In en, this message translates to:
  /// **'Cancel paid subscriptions first. Deleting the account may not stop billing.'**
  String get deleteWarningSubscriptions;

  /// Steps heading.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get deletePanelStepsTitle;

  /// Opens the platform's own page; shows only the host.
  ///
  /// In en, this message translates to:
  /// **'Open official page ({host})'**
  String deletePanelOpenOfficial(String host);

  /// When a person last checked the guide.
  ///
  /// In en, this message translates to:
  /// **'Last verified {date}'**
  String deletePanelLastVerified(String date);

  /// Date an unverified guide was written.
  ///
  /// In en, this message translates to:
  /// **'Drafted {date}'**
  String deletePanelDrafted(String date);

  /// Opens a prefilled GitHub issue with only the guide name.
  ///
  /// In en, this message translates to:
  /// **'Report outdated guide'**
  String get deletePanelReportOutdated;

  /// Fallback title.
  ///
  /// In en, this message translates to:
  /// **'No guide for {domain} yet'**
  String deletePanelNoGuideTitle(String domain);

  /// Heading for general steps.
  ///
  /// In en, this message translates to:
  /// **'General steps'**
  String get deletePanelGenericStepsTitle;

  /// General step.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account on the company\'s website or app.'**
  String get deleteGenericStep1;

  /// General step.
  ///
  /// In en, this message translates to:
  /// **'Look in account, privacy or security settings for an option to close or delete the account.'**
  String get deleteGenericStep2;

  /// General step.
  ///
  /// In en, this message translates to:
  /// **'If there isn\'t one, send the company the data-erasure request below from the email address you use with them.'**
  String get deleteGenericStep3;

  /// General step.
  ///
  /// In en, this message translates to:
  /// **'Keep the confirmation you receive.'**
  String get deleteGenericStep4;

  /// Template heading.
  ///
  /// In en, this message translates to:
  /// **'Data-erasure request (GDPR / India DPDP)'**
  String get deletePanelTemplateTitle;

  /// Template explanation.
  ///
  /// In en, this message translates to:
  /// **'Copy it, fill in the parts in [brackets] and send it from your own email to the company\'s privacy or support address. {appName} doesn\'t send it and doesn\'t add any of your details.'**
  String deletePanelTemplateHint(String appName);

  /// Copies the template.
  ///
  /// In en, this message translates to:
  /// **'Copy request'**
  String get deletePanelCopyTemplate;

  /// Shown after copying.
  ///
  /// In en, this message translates to:
  /// **'Copied. Paste it into a new email.'**
  String get deletePanelCopied;

  /// Opens a prefilled GitHub issue with only the domain.
  ///
  /// In en, this message translates to:
  /// **'Suggest a guide for {domain}'**
  String deletePanelSuggestGuide(String domain);

  /// Heading of the guide list.
  ///
  /// In en, this message translates to:
  /// **'Guides'**
  String get deletePanelAllGuidesTitle;

  /// Heading above the general steps when no sender is chosen.
  ///
  /// In en, this message translates to:
  /// **'Platform not listed?'**
  String get deletePanelNotListed;

  /// Back to the guide list.
  ///
  /// In en, this message translates to:
  /// **'All guides'**
  String get deletePanelBackToList;

  /// Heading for a guide note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get deletePanelNote;

  /// Subject of the data-erasure request.
  ///
  /// In en, this message translates to:
  /// **'Request to delete my personal data'**
  String get erasureTemplateSubject;

  /// Body of the data-erasure request; the person fills in the bracketed parts.
  ///
  /// In en, this message translates to:
  /// **'Hello {company} team,\n\nI am asking you to close my account and erase all personal data you hold about me, under Article 17 of the EU General Data Protection Regulation (GDPR) and, where it applies, Section 12 of India\'s Digital Personal Data Protection Act, 2023.\n\nThe email address registered with my account is: [your email address]\n\nPlease confirm in writing once my account and personal data have been deleted. If you need anything to verify my identity, please tell me what you need. Under the GDPR, please respond within one month.\n\nThank you,\n[your name]'**
  String erasureTemplateBody(String company);

  /// Finish summary heading.
  ///
  /// In en, this message translates to:
  /// **'Your clean-up so far'**
  String get finishSummaryTitle;

  /// Finish summary: senders unsubscribed or with a request sent.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribed or requested'**
  String get finishSummaryUnsubscribed;

  /// Finish summary: senders still sending after a request.
  ///
  /// In en, this message translates to:
  /// **'Still receiving'**
  String get finishSummaryStillReceiving;

  /// Finish summary: senders whose Delete-account guide was opened.
  ///
  /// In en, this message translates to:
  /// **'Deletion guides opened'**
  String get finishSummaryGuidesOpened;

  /// Explains where the Finish summary comes from.
  ///
  /// In en, this message translates to:
  /// **'Counted on this device from saved sender data. No subjects or message content.'**
  String get finishSummaryNote;

  /// Finish screen privacy message.
  ///
  /// In en, this message translates to:
  /// **'{appName} keeps nothing about you on a server. When you are done, remove the app password at your email provider and, if you bought Pro, cancel the subscription in Google Play or the App Store. Uninstalling the app removes everything it stored on this device.'**
  String finishPrivacyMessage(String appName);

  /// Wipe confirmation title.
  ///
  /// In en, this message translates to:
  /// **'Wipe all local data?'**
  String get wipeConfirmTitle;

  /// Wipe confirmation body.
  ///
  /// In en, this message translates to:
  /// **'This removes your saved email address and app password, scan results, sender list and setup progress from this device. It can\'t be undone. Your mailbox is not changed.'**
  String get wipeConfirmBody;

  /// Wipe confirmation button.
  ///
  /// In en, this message translates to:
  /// **'Wipe everything'**
  String get wipeConfirmAction;

  /// Shown when a wipe step failed.
  ///
  /// In en, this message translates to:
  /// **'Some data could not be removed. Please try again.'**
  String get wipeFailedMessage;

  /// Generic cancel button in dialogs.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dialogCancel;

  /// Settings screen title and app bar tooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings: disconnect action.
  ///
  /// In en, this message translates to:
  /// **'Disconnect mailbox'**
  String get settingsDisconnectTitle;

  /// Settings: disconnect explanation.
  ///
  /// In en, this message translates to:
  /// **'Removes the saved email address and app password only. Scan results stay.'**
  String get settingsDisconnectSubtitle;

  /// Settings: disconnect disabled subtitle.
  ///
  /// In en, this message translates to:
  /// **'No mailbox connected'**
  String get settingsNoMailbox;

  /// Disconnect confirmation title.
  ///
  /// In en, this message translates to:
  /// **'Disconnect mailbox?'**
  String get disconnectConfirmTitle;

  /// Disconnect confirmation body.
  ///
  /// In en, this message translates to:
  /// **'The saved email address and app password will be removed from this device. Scan results stay until you wipe them. To fully revoke access, also remove the app password at your email provider.'**
  String get disconnectConfirmBody;

  /// Disconnect confirmation button.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnectConfirmAction;

  /// Shown after disconnecting.
  ///
  /// In en, this message translates to:
  /// **'Mailbox disconnected. The email address and app password were removed from this device.'**
  String get disconnectDoneMessage;

  /// Settings: wipe action.
  ///
  /// In en, this message translates to:
  /// **'Wipe all local data'**
  String get settingsWipeTitle;

  /// Settings: wipe explanation.
  ///
  /// In en, this message translates to:
  /// **'Removes everything this app stored on this device.'**
  String get settingsWipeSubtitle;

  /// Settings: privacy page entry.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacyTitle;

  /// Settings: privacy page subtitle.
  ///
  /// In en, this message translates to:
  /// **'What the app reads, keeps and connects to'**
  String get settingsPrivacySubtitle;

  /// Settings: about entry.
  ///
  /// In en, this message translates to:
  /// **'About {appName}'**
  String settingsAboutTitle(String appName);

  /// Settings: app version.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String settingsVersion(String version, String build);

  /// Settings: licenses entry.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get settingsLicensesTitle;

  /// Stored-data panel title.
  ///
  /// In en, this message translates to:
  /// **'What is stored on this device'**
  String get storedDataTitle;

  /// Stored-data panel: credentials row.
  ///
  /// In en, this message translates to:
  /// **'Email address and app password'**
  String get storedDataCredentials;

  /// Stored-data panel: credentials present.
  ///
  /// In en, this message translates to:
  /// **'Saved in secure storage'**
  String get storedDataCredentialsYes;

  /// Stored-data panel: no credentials.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get storedDataCredentialsNo;

  /// Stored-data panel: sender count row.
  ///
  /// In en, this message translates to:
  /// **'Senders stored'**
  String get storedDataSenders;

  /// Stored-data panel: last scan row.
  ///
  /// In en, this message translates to:
  /// **'Last scan'**
  String get storedDataLastScan;

  /// Stored-data panel: no scan yet.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get storedDataNever;

  /// Stored-data panel: protection row.
  ///
  /// In en, this message translates to:
  /// **'Protection'**
  String get storedDataProtection;

  /// Stored-data panel: protected storage.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device, excluded from backups'**
  String get storedDataProtected;

  /// Stored-data panel: memory-only mode.
  ///
  /// In en, this message translates to:
  /// **'This session only. Device protection is unavailable, so nothing is saved to disk.'**
  String get storedDataMemoryOnly;

  /// Stored-data panel: a store could not be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read'**
  String get storedDataUnknown;

  /// Stored-data panel footnote.
  ///
  /// In en, this message translates to:
  /// **'Read live from the app\'s storage each time you open this.'**
  String get storedDataFootnote;

  /// Privacy page title.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacyTitle;

  /// Privacy page intro.
  ///
  /// In en, this message translates to:
  /// **'{appName} cleans up your inbox on your phone. It has no server, so nothing about you is collected, sold or shared.'**
  String privacyIntro(String appName);

  /// Privacy page: no accounts line.
  ///
  /// In en, this message translates to:
  /// **'There are no user accounts, so there is no account to delete. To remove everything, use Wipe all local data or uninstall the app.'**
  String get privacyNoAccounts;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'What the app reads'**
  String get privacyReadsTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'It signs in to your email provider with an app password you create and opens your inbox read-only: it never marks mail as read, moves or deletes anything. From each message it reads only these headers: From, Subject, Date, List-Unsubscribe, List-Unsubscribe-Post, List-Id and Precedence. The first scan covers the last 30 days; later scans read only newer mail. It never reads message bodies or attachments.'**
  String get privacyReadsBody;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'Used in memory only'**
  String get privacyMemoryTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'Subject lines are used only to sort senders into categories while the app is open. They are never saved or shown. Full unsubscribe links and addresses are read fresh when you unsubscribe and dropped right after.'**
  String get privacyMemoryBody;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device'**
  String get privacyStoredTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'• Your email address, app password and server settings, in the system\'s secure storage (iOS Keychain or Android Keystore), for this device only.\n• A sender list: each sender\'s address (addresses with tracking codes are cut down to the domain), name, domain and mailing-list ID; how many emails and when; the unsubscribe method and its website domain (not the link); the category; your unsubscribe status; and when you opened a deletion guide.\n• Where the last scan stopped, so the next scan reads only new mail.\n• Which setup guide step you were on.\nIt stays until you wipe it, disconnect (removes the credentials) or uninstall the app. Nothing is kept on a server.'**
  String get privacyStoredBody;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get privacyBackupsTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'On Android, app backups and device-to-device transfer are turned off. On iOS, the app\'s data folder is excluded from iCloud and computer backups, and the Keychain entry stays on this device. If iOS can\'t confirm the data folder is protected (for example, the device has no passcode), the app saves no scan results and keeps them in memory for this session only.'**
  String get privacyBackupsBody;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'Where the app connects'**
  String get privacyNetworkTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'• Your email provider\'s IMAP server, over TLS, to read headers.\n• When you unsubscribe: the sender\'s one-click unsubscribe address (sent without cookies or app identifiers), the sender\'s unsubscribe page in the in-app browser, or a prefilled email in your mail app.\n• When you tap a link: your provider\'s help pages, a service\'s official account-deletion page, or GitHub to report or suggest a guide (only the guide name or website domain is filled in).\nGuides are built into the app and are not downloaded. Websites you open see your IP address, as any website does. The app makes no other connections.'**
  String get privacyNetworkBody;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'What the app never does'**
  String get privacyNeverTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'No analytics, ads, tracking or crash reporting. No AI services: senders are sorted on your phone with simple rules. No user accounts. Nothing is sent to the developer.'**
  String get privacyNeverBody;

  /// Privacy section title.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get privacyPaymentsTitle;

  /// Privacy section body.
  ///
  /// In en, this message translates to:
  /// **'If you buy Pro, Google Play or the App Store handles the payment. The app never sees your card details.'**
  String get privacyPaymentsBody;

  /// Privacy page contact line.
  ///
  /// In en, this message translates to:
  /// **'Questions? Open an issue on the project\'s GitHub page.'**
  String get privacyContact;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
