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
/// `supportedLocales` list.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
  ];

  String get appTitle;
  String get navConnectLabel;
  String get navReviewLabel;
  String get navFinishLabel;
  String get connectPlaceholderTitle;
  String get connectPlaceholderBody;
  String get reviewPlaceholderTitle;
  String get reviewPlaceholderBody;
  String get finishPlaceholderTitle;
  String get finishPlaceholderBody;
  String get privacyBadgeLabel;
  String get connectEmailLabel;
  String get connectEmailHint;
  String connectMatchedProviderHint(String providerName);
  String get connectWhyNeedThisLabel;
  String get connectPrivacySheetTitle;
  String get connectPrivacySheetBody1;
  String get connectPrivacySheetBody2;
  String get connectPrivacySheetBody3;
  String get connectPrivacySheetClose;
  String get connectMoreComingSoonTitle;
  String get connectMoreComingSoonSubtitle;
  String get connectStartSetupButton;
  String get connectSelectProviderPrompt;
  String wizardStepCounter(int current, int total);
  String get wizardBackLabel;
  String get wizardDoneNextLabel;
  String get wizardOpenBrowserFailed;
  String get wizardInputEmailLabel;
  String get wizardInputEmailHint;
  String get wizardInputEmailRequired;
  String get wizardInputEmailInvalid;
  String wizardSigningInAs(String email);
  String get wizardEditEmailLabel;
  String wizardEmailDomainMismatchHint(String article, String providerName);
  String get wizardInputPasswordLabel;
  String get wizardInputPasswordHint;
  String get wizardInputPasswordRequired;
  String get wizardPasteLabel;
  String get wizardPasteEmptyNotice;
  String get wizardShowPasswordLabel;
  String get wizardHidePasswordLabel;
  String get wizardClearClipboardPrompt;
  String get wizardClearClipboardButton;
  String get wizardClipboardCleared;
  String get wizardTestConnectionLabel;
  String get wizardTestingConnectionLabel;
  String wizardSuccessTitle(String providerName);
  String get wizardSuccessBody;
  String get wizardGoToReviewLabel;
  String get errorAuthFailedGeneral;
  String get errorAuthFailedIcloud;
  String errorNetwork(String host);
  String get errorTimeout;
  String get errorTls;
  String get errorServerRejected;
  String get errorConnectionMissingHost;
  String get errorGeneric;
  String get finishRevokeSectionTitle;
  String get finishProviderPickerLabel;
  String finishLastVerified(String date);
  String get finishWipeButtonLabel;
  String get finishWipeSuccessMessage;
  String get guideLoadErrorFallback;
  String get scanSummaryBadge;
  String get scanSummaryTitle;
  String get scanSummarySubtitle;
  String get scanSummarySubscriptionsFound;
  String get scanSummaryMonthlyEmails;
  String get scanSummaryNoiseScore;
  String get scanSummaryTopSendersHeading;
  String get scanSummaryReviewCta;
  String get reviewSummaryNoiseLabel;
  String get reviewSummarySendersLabel;
  String get reviewSummaryMonthlyLabel;
  String get reviewNoiseCalm;
  String get reviewNoiseModerate;
  String get reviewNoiseNoisy;
  String get reviewNoiseOverwhelming;
  String get reviewStillReceivingTitle;
  String get reviewStillReceivingSubtitle;
  String get reviewDeleteAccountTitle;
  String get reviewDeleteAccountSubtitle;
  String reviewComingSoonNotice(String featureName);
  String get reviewCategoryAll;
  String get categoryNewsletters;
  String get categoryPromotions;
  String get categorySocial;
  String get categoryJobAlerts;
  String get categoryFinance;
  String get categoryTravel;
  String get categoryProductUpdates;
  String get categoryForums;
  String get categoryOther;
  String get reviewSearchLabel;
  String get reviewSearchHint;
  String get reviewClearSearchLabel;
  String get reviewSortLabel;
  String get sortNoisiest;
  String get sortMostMessages;
  String get sortHighestFrequency;
  String get sortMostRecent;
  String get sortAlphabetical;
  String reviewKeepPromptHeadline(String category);
  String get reviewKeepPromptBodyZero;
  String reviewKeepPromptBodySome(int keptCount, int restCount);
  String reviewKeepPromptBodyMany(int keptCount);
  String reviewBulkSelectRestLabel(int count);
  String get reviewKeepButtonLabel;
  String get reviewUnsubscribeButtonLabel;
  String get reviewEditCategoryTitle;
  String reviewEditCategoryReset(String category);
  String reviewSenderVolume(int count);
  String reviewSenderFrequency(String rate);
  String reviewSenderLastSeen(String date);
  String get unsubscribeMethodOneClick;
  String get unsubscribeMethodHttps;
  String get unsubscribeMethodMailto;
  String get unsubscribeMethodNone;
  String reviewStickySelectedCount(int count);
  String reviewStickyKeptCount(int count);
  String get reviewStickyClearLabel;
  String reviewStickyProceedLabel(int count);
  String reviewNoExecutionNotice(int count);
  String get reviewFilteredEmptyTitle;
  String get reviewFilteredEmptyBody;
  String get reviewClearFiltersButton;
  String get reviewLoadingLabel;
  String get reviewScanInboxButton;
  String get reviewViewSummaryButton;
  String get reviewDeleteSenderTooltip;
  String get reviewSenderStillReceivingLabel;
  String get reviewDeleteAccountPlaceholder;
  String get reviewStillReceivingPlaceholder;
  String get reviewScanCancelButton;
  String reviewScanProgressLabel(int fetched, int total);
  String reviewScanProgressIndeterminate(int fetched);
  String get reviewScanConnectPrompt;
  String get reviewEmptyNoResultsTitle;
  String get reviewEmptyNoResultsBody;
  String get reviewErrorOfflineTitle;
  String get reviewErrorOfflineBody;
  String get reviewErrorAuthFailedTitle;
  String get reviewErrorAuthFailedBody;
  String get reviewReconnectButton;
  String get reviewScanCancelledNotice;
  String get reviewRescanButton;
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
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". '
    'This is likely an issue with the localizations generation tool.',
  );
}
