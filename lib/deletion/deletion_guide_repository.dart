import 'package:flutter/services.dart';

import '../onboarding/guide_repository.dart';
import 'deletion_guide.dart';
import 'deletion_guide_matcher.dart';
import 'public_suffix_list.dart';

/// Loaded deletion guides plus the matcher over them.
final class DeletionGuideLibrary {
  /// Creates a [DeletionGuideLibrary].
  const DeletionGuideLibrary({
    required this.catalog,
    required this.matcher,
    required this.fromRemote,
  });

  /// Validated guides.
  final DeletionGuideCatalog catalog;

  /// Matches senders to guides by registrable domain.
  final DeletionGuideMatcher matcher;

  /// Whether the guides came from a validated remote refresh.
  final bool fromRemote;
}

/// Loads `deletion-guides.json` with the same mechanism as the setup guides
/// (Step 3): the bundled copy, optionally refreshed from a static HTTPS URL
/// with no user data, and rejected (falling back to the bundled copy) when
/// the remote document fails schema validation.
final class DeletionGuideRepository {
  /// Creates a [DeletionGuideRepository].
  DeletionGuideRepository({
    AssetBundle? assetBundle,
    GuideRemoteFetcher? remoteFetcher,
    this.remoteUri,
  })  : _assetBundle = assetBundle ?? rootBundle,
        _remoteFetcher = remoteFetcher ?? ZeroIdentityHttpGuideFetcher();

  /// Bundled guides.
  static const String bundledAssetPath = 'assets/guides/deletion-guides.json';

  /// Bundled Public Suffix List (publicsuffix.org, MPL-2.0).
  static const String publicSuffixAssetPath =
      'assets/psl/public_suffix_list.dat';

  final AssetBundle _assetBundle;
  final GuideRemoteFetcher _remoteFetcher;

  /// Optional static HTTPS URL of a newer `deletion-guides.json`.
  final Uri? remoteUri;

  Future<DeletionGuideLibrary>? _loading;

  /// Loads once and caches the result.
  Future<DeletionGuideLibrary> load({bool refreshRemote = true}) =>
      _loading ??= _load(refreshRemote: refreshRemote);

  Future<DeletionGuideLibrary> _load({required bool refreshRemote}) async {
    final suffixes = PublicSuffixList.parse(
      await _assetBundle.loadString(publicSuffixAssetPath),
    );
    final loaded = await loadValidatedGuideJson<DeletionGuideCatalog>(
      assetBundle: _assetBundle,
      assetPath: bundledAssetPath,
      parse: (raw) => DeletionGuideCatalog.fromJsonString(raw, suffixes),
      fetcher: _remoteFetcher,
      remoteUri: remoteUri,
      refreshRemote: refreshRemote,
    );
    return DeletionGuideLibrary(
      catalog: loaded.value,
      matcher: DeletionGuideMatcher(loaded.value, suffixes),
      fromRemote: loaded.fromRemote,
    );
  }
}
