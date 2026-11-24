import 'package:material_ui/material_ui.dart';

import '../../analysis/analysis_models.dart';
import '../../analysis/sender_category.dart';
import '../../core/models/unsubscribe_method.dart';
import '../../l10n/app_localizations.dart';
import 'review_dashboard_controller.dart';

const List<String> _shortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Localized label for [category].
String localizedCategoryLabel(
  AppLocalizations l10n,
  SenderCategory category,
) {
  return switch (category) {
    SenderCategory.newsletters => l10n.categoryNewsletters,
    SenderCategory.promotions => l10n.categoryPromotions,
    SenderCategory.social => l10n.categorySocial,
    SenderCategory.jobAlerts => l10n.categoryJobAlerts,
    SenderCategory.finance => l10n.categoryFinance,
    SenderCategory.travel => l10n.categoryTravel,
    SenderCategory.productUpdates => l10n.categoryProductUpdates,
    SenderCategory.forums => l10n.categoryForums,
    SenderCategory.other => l10n.categoryOther,
  };
}

/// Localized label for [method].
String localizedUnsubscribeLabel(
  AppLocalizations l10n,
  UnsubscribeMethod method,
) {
  return switch (method) {
    UnsubscribeMethod.oneClick => l10n.unsubscribeMethodOneClick,
    UnsubscribeMethod.https => l10n.unsubscribeMethodHttps,
    UnsubscribeMethod.mailto => l10n.unsubscribeMethodMailto,
    UnsubscribeMethod.none => l10n.unsubscribeMethodNone,
  };
}

/// Localized label for [level].
String localizedNoiseLevel(
  AppLocalizations l10n,
  InboxNoiseLevel level,
) {
  return switch (level) {
    InboxNoiseLevel.calm => l10n.reviewNoiseCalm,
    InboxNoiseLevel.moderate => l10n.reviewNoiseModerate,
    InboxNoiseLevel.noisy => l10n.reviewNoiseNoisy,
    InboxNoiseLevel.overwhelming => l10n.reviewNoiseOverwhelming,
  };
}

/// Localized label for [option].
String localizedSortOption(
  AppLocalizations l10n,
  SenderSortOption option,
) {
  return switch (option) {
    SenderSortOption.noisiest => l10n.sortNoisiest,
    SenderSortOption.mostMessages => l10n.sortMostMessages,
    SenderSortOption.highestFrequency => l10n.sortHighestFrequency,
    SenderSortOption.mostRecent => l10n.sortMostRecent,
    SenderSortOption.alphabetical => l10n.sortAlphabetical,
  };
}

/// Formats monthly frequency neatly without trailing `.0`.
///
/// Rates of 10 or more are rounded to whole numbers (`12.5` -> `13`); lower
/// non-integer rates keep one decimal (`4.5` -> `4.5`).
String formatMonthlyRate(double rate) {
  if (rate >= 10 || rate == rate.roundToDouble()) {
    return rate.round().toString();
  }
  return rate.toStringAsFixed(1);
}

/// Formats a UTC or local date concisely as `Oct 24, 2026`.
String formatShortDate(DateTime date) {
  final utc = date.toUtc();
  final month = _shortMonths[utc.month - 1];
  return '$month ${utc.day}, ${utc.year}';
}

/// Best user-facing title for a [SenderAnalysis].
String senderDisplayTitle(SenderAnalysis sender) {
  final name = sender.displayName?.trim();
  if (name != null && name.isNotEmpty) {
    return name;
  }
  if (sender.senderDomain.isNotEmpty) {
    return sender.senderDomain;
  }
  return sender.primaryAddress;
}

/// Subtitle showing `List-Id` or address/domain context without redundancy.
String senderSubtitle(SenderAnalysis sender) {
  final listId = sender.listId;
  if (listId != null && listId.isNotEmpty) {
    return listId;
  }
  if (sender.senderDomain.isNotEmpty &&
      sender.primaryAddress.isNotEmpty &&
      senderDisplayTitle(sender) != sender.primaryAddress) {
    return sender.primaryAddress;
  }
  return sender.senderDomain;
}

/// WCAG AA container and foreground color pair for [InboxNoiseLevel].
({Color background, Color foreground}) noiseBadgeColors(
  ColorScheme scheme,
  InboxNoiseLevel level,
) {
  switch (level) {
    case InboxNoiseLevel.calm:
      return (
        background: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
      );
    case InboxNoiseLevel.moderate:
      return (
        background: scheme.secondaryContainer,
        foreground: scheme.onSecondaryContainer,
      );
    case InboxNoiseLevel.noisy:
      return (
        background: scheme.tertiaryContainer,
        foreground: scheme.onTertiaryContainer,
      );
    case InboxNoiseLevel.overwhelming:
      return (
        background: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
      );
  }
}
