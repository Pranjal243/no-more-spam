import 'deletion_guide.dart';

/// Prefilled GitHub issue links for guide feedback.
///
/// They carry only public guide data: a guide slug or a registrable domain.
/// Never email addresses, sender names, subjects or any other message data.
abstract final class GuideFeedbackLinks {
  /// Public repository that tracks guide issues.
  static const String repository = 'https://github.com/Pranjal243/no-more-spam';

  static final RegExp _domainPattern = RegExp(
    r'^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
  );

  /// "Report outdated" for [guide]: only its slug and lastVerified date.
  static Uri reportOutdated(DeletionGuide guide) => _newIssue(
        title: 'Outdated deletion guide: ${guide.slug}',
        labels: 'guide-outdated',
        body: 'Guide: ${guide.slug}\n'
            'Last verified: ${guide.lastVerifiedIso}\n\n'
            'What is out of date? (Please do not include email addresses '
            'or message content.)\n',
      );

  /// "Suggest a guide" for [registrableDomain] (for example `example.com`).
  /// Returns `null` unless the value is a plain lower-case domain, so an
  /// address or anything else can never end up in the issue.
  static Uri? suggestGuide(String registrableDomain) {
    if (!_domainPattern.hasMatch(registrableDomain)) {
      return null;
    }
    return _newIssue(
      title: 'Deletion guide request: $registrableDomain',
      labels: 'guide-request',
      body: 'Platform domain: $registrableDomain\n\n'
          '(Please do not include email addresses or message content.)\n',
    );
  }

  static Uri _newIssue({
    required String title,
    required String labels,
    required String body,
  }) =>
      Uri.parse('$repository/issues/new').replace(
        queryParameters: <String, String>{
          'title': title,
          'labels': labels,
          'body': body,
        },
      );
}
