import 'deletion_guide.dart';
import 'public_suffix_list.dart';

/// Finds the deletion guide for a sender.
///
/// The sender's host is reduced to its registrable domain with the Public
/// Suffix List (`mail.amazon.co.uk` -> `amazon.co.uk`) and must equal one of
/// a guide's domains exactly. There is no substring or prefix matching, so
/// look-alikes such as `amazon-deals.example` or `amazon.com.evil.example`
/// (registrable domain `evil.example`) never match.
final class DeletionGuideMatcher {
  /// Creates a [DeletionGuideMatcher] over [catalog].
  DeletionGuideMatcher(this.catalog, this.suffixes)
      : _byDomain = <String, DeletionGuide>{
          for (final guide in catalog.guides)
            for (final domain in guide.domains) domain: guide,
        };

  /// Guides to match against.
  final DeletionGuideCatalog catalog;

  /// Public Suffix List used to find registrable domains.
  final PublicSuffixList suffixes;

  final Map<String, DeletionGuide> _byDomain;

  /// Registrable domain of a host or email address, or `null`.
  String? registrableDomainOf(String hostOrAddress) {
    final at = hostOrAddress.lastIndexOf('@');
    final host = at >= 0 ? hostOrAddress.substring(at + 1) : hostOrAddress;
    return suffixes.registrableDomain(host);
  }

  /// The guide for [hostOrAddress] (a sender domain, subdomain or address),
  /// or `null` when no guide covers its registrable domain.
  DeletionGuide? match(String hostOrAddress) {
    final registrable = registrableDomainOf(hostOrAddress);
    return registrable == null ? null : _byDomain[registrable];
  }
}
