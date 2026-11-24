import 'provider_guides.dart';

/// Matches user email domains locally against supported IMAP providers.
abstract final class ProviderDomainMatcher {
  static final RegExp _whitespacePattern = RegExp(r'\s');
  static final RegExp _domainLabelPattern = RegExp(r'^[a-zA-Z0-9-]+$');
  static final RegExp _asciiLetterPattern = RegExp(r'[a-zA-Z]');

  static const Map<String, String> _exactDomains = <String, String>{
    'gmail.com': 'gmail_imap',
    'googlemail.com': 'gmail_imap',
    'ymail.com': 'yahoo_imap',
    'icloud.com': 'icloud_imap',
    'me.com': 'icloud_imap',
    'mac.com': 'icloud_imap',
  };

  /// Returns whether [email] has a valid `local@domain.tld` format.
  static bool isValidEmailFormat(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty || _whitespacePattern.hasMatch(trimmed)) {
      return false;
    }
    final atIndex = trimmed.indexOf('@');
    if (atIndex <= 0 || atIndex != trimmed.lastIndexOf('@')) {
      return false;
    }
    final localPart = trimmed.substring(0, atIndex);
    final domain = trimmed.substring(atIndex + 1);
    if (localPart.startsWith('.') ||
        localPart.endsWith('.') ||
        localPart.contains('..')) {
      return false;
    }
    if (domain.isEmpty ||
        domain.startsWith('.') ||
        domain.endsWith('.') ||
        domain.contains('..')) {
      return false;
    }
    final labels = domain.split('.');
    if (labels.length < 2) {
      return false;
    }
    for (final label in labels) {
      if (label.isEmpty ||
          label.startsWith('-') ||
          label.endsWith('-') ||
          !_domainLabelPattern.hasMatch(label)) {
        return false;
      }
    }
    final tld = labels.last;
    return tld.length >= 2 && _asciiLetterPattern.hasMatch(tld);
  }

  /// Extracts the lowercase domain from [email], or `null` when malformed.
  static String? extractNormalizedDomain(String email) {
    final trimmed = email.trim().toLowerCase();
    if (trimmed.isEmpty || _whitespacePattern.hasMatch(trimmed)) {
      return null;
    }
    final atIndex = trimmed.indexOf('@');
    if (atIndex <= 0 || atIndex != trimmed.lastIndexOf('@')) {
      return null;
    }
    var domain = trimmed.substring(atIndex + 1);
    while (domain.endsWith('.')) {
      domain = domain.substring(0, domain.length - 1);
    }
    if (domain.isEmpty || !domain.contains('.') || domain.startsWith('.')) {
      return null;
    }
    return domain;
  }

  /// Returns whether [email]'s domain matches [guide]'s supported domains.
  static bool matchesGuideDomains(String email, ProviderGuide guide) {
    if (!isValidEmailFormat(email)) {
      return false;
    }
    final domain = extractNormalizedDomain(email);
    if (domain == null) {
      return false;
    }
    if (guide.supportedDomains.isNotEmpty) {
      for (final pattern in guide.supportedDomains) {
        if (_matchesDomainPattern(domain, pattern)) {
          return true;
        }
      }
      return false;
    }
    if (_exactDomains[domain] == guide.id) {
      return true;
    }
    return guide.id == 'yahoo_imap' && _matchesYahooWildcard(domain);
  }

  /// Returns `'an'` or `'a'` for English phrases starting with [phrase].
  static String indefiniteArticleFor(String phrase) {
    final trimmed = phrase.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return 'a';
    }
    const vowels = 'aeiou';
    return vowels.contains(trimmed[0]) ? 'an' : 'a';
  }

  /// Returns the matching provider ID for [email], or `null` when unrecognized.
  ///
  /// Matches:
  /// - Gmail: `gmail.com`, `googlemail.com`
  /// - Yahoo: `yahoo.*`, `ymail.com`
  /// - iCloud: `icloud.com`, `me.com`, `mac.com`
  ///
  /// When [catalog] is supplied, also checks each guide's `supportedDomains`.
  static String? matchProviderId(
    String email, {
    ProviderGuideCatalog? catalog,
  }) {
    final domain = extractNormalizedDomain(email);
    if (domain == null) {
      return null;
    }

    if (catalog != null) {
      for (final guide in catalog.providers) {
        for (final pattern in guide.supportedDomains) {
          if (_matchesDomainPattern(domain, pattern)) {
            return guide.id;
          }
        }
      }
    }

    final exact = _exactDomains[domain];
    if (exact != null) {
      return exact;
    }
    if (_matchesYahooWildcard(domain)) {
      return 'yahoo_imap';
    }
    return null;
  }

  static bool _matchesDomainPattern(String domain, String rawPattern) {
    final pattern = rawPattern.trim().toLowerCase();
    if (pattern.endsWith('.*')) {
      final prefix = pattern.substring(0, pattern.length - 1);
      if (!domain.startsWith(prefix)) {
        return false;
      }
      final suffix = domain.substring(prefix.length);
      return suffix.isNotEmpty &&
          !suffix.startsWith('.') &&
          !suffix.endsWith('.');
    }
    return domain == pattern;
  }

  static bool _matchesYahooWildcard(String domain) {
    return _matchesDomainPattern(domain, 'yahoo.*');
  }
}
