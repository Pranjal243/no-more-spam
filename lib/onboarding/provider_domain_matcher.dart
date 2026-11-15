import 'provider_guides.dart';

/// Matches user email domains locally against supported IMAP providers.
abstract final class ProviderDomainMatcher {
  static const Map<String, String> _exactDomains = <String, String>{
    'gmail.com': 'gmail_imap',
    'googlemail.com': 'gmail_imap',
    'ymail.com': 'yahoo_imap',
    'icloud.com': 'icloud_imap',
    'me.com': 'icloud_imap',
    'mac.com': 'icloud_imap',
  };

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
    final trimmed = email.trim().toLowerCase();
    if (trimmed.isEmpty || trimmed.contains(' ')) {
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
