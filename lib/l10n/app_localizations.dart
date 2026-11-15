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
