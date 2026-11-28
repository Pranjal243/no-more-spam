import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'provider_guides.dart';

/// Read-only transport for fetching a static HTTPS guide JSON document.
abstract interface class GuideRemoteFetcher {
  /// Fetches raw JSON text from static [uri], or `null` when unavailable.
  ///
  /// Implementations must send no user data, cookies, or tracking headers.
  Future<String?> fetchJson(Uri uri);
}

/// Result returned when loading provider setup guides.
final class GuideLoadResult {
  /// Creates a [GuideLoadResult].
  const GuideLoadResult({
    required this.catalog,
    required this.fromRemote,
  });

  /// Validated provider guide catalog.
  final ProviderGuideCatalog catalog;

  /// Whether [catalog] came from a validated remote refresh rather than the
  /// bundled asset copy.
  final bool fromRemote;
}

/// Default [GuideRemoteFetcher] sending a bare, unauthenticated HTTPS GET.
final class ZeroIdentityHttpGuideFetcher implements GuideRemoteFetcher {
  /// Creates a [ZeroIdentityHttpGuideFetcher].
  ZeroIdentityHttpGuideFetcher({
    this.timeout = const Duration(seconds: 5),
    this.maxBytes = 512 * 1024,
  });

  /// Network request timeout.
  final Duration timeout;

  /// Maximum payload size accepted from remote JSON hosts.
  final int maxBytes;

  @override
  Future<String?> fetchJson(Uri uri) async {
    if (!isSafeStaticGuideUri(uri)) {
      return null;
    }
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = null;
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      // A static guide host has no reason to redirect, and following one
      // could leave HTTPS.
      request.followRedirects = false;
      request.cookies.clear();
      request.headers.removeAll(HttpHeaders.cookieHeader);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        return null;
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) {
          return null;
        }
      }
      return utf8.decode(bytes);
    } on Object catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Ensures [uri] is strictly `https://` with no query string or userInfo.
  static bool isSafeStaticGuideUri(Uri uri) {
    return uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty &&
        !uri.hasQuery &&
        uri.userInfo.isEmpty;
  }
}

/// Result of [loadValidatedGuideJson].
final class ValidatedGuideJson<T> {
  /// Creates a [ValidatedGuideJson].
  const ValidatedGuideJson({required this.value, required this.fromRemote});

  /// The validated document.
  final T value;

  /// Whether [value] came from a validated remote refresh.
  final bool fromRemote;
}

/// Loads the bundled JSON asset at [assetPath], validates it with [parse],
/// and, when [refreshRemote] and a safe [remoteUri] are given, tries a
/// zero-identity HTTPS refresh through [fetcher]. Remote data that fails
/// [parse] (schema validation), any network failure and any unsafe URL all
/// fall back to the bundled copy. Shared by every guide file.
Future<ValidatedGuideJson<T>> loadValidatedGuideJson<T>({
  required AssetBundle assetBundle,
  required String assetPath,
  required T Function(String raw) parse,
  required GuideRemoteFetcher fetcher,
  Uri? remoteUri,
  bool refreshRemote = true,
}) async {
  final bundled = parse(await assetBundle.loadString(assetPath));
  final uri = remoteUri;
  if (!refreshRemote ||
      uri == null ||
      !ZeroIdentityHttpGuideFetcher.isSafeStaticGuideUri(uri)) {
    return ValidatedGuideJson<T>(value: bundled, fromRemote: false);
  }
  try {
    final remoteRaw = await fetcher.fetchJson(uri);
    if (remoteRaw == null || remoteRaw.trim().isEmpty) {
      return ValidatedGuideJson<T>(value: bundled, fromRemote: false);
    }
    return ValidatedGuideJson<T>(value: parse(remoteRaw), fromRemote: true);
  } on Object catch (_) {
    return ValidatedGuideJson<T>(value: bundled, fromRemote: false);
  }
}

/// Loads bundled guides and optionally refreshes them from a static HTTPS URL.
final class GuideRepository {
  /// Creates a [GuideRepository].
  GuideRepository({
    AssetBundle? assetBundle,
    GuideRemoteFetcher? remoteFetcher,
    this.remoteUri,
  })  : _assetBundle = assetBundle ?? rootBundle,
        _remoteFetcher = remoteFetcher ?? ZeroIdentityHttpGuideFetcher();

  /// Asset key for the bundled offline copy of `provider_guides.json`.
  static const String bundledAssetPath = 'assets/guides/provider_guides.json';

  final AssetBundle _assetBundle;
  final GuideRemoteFetcher _remoteFetcher;

  /// Optional static HTTPS JSON URL refreshed at launch with zero user data.
  final Uri? remoteUri;

  /// Loads and validates the bundled guide asset.
  Future<ProviderGuideCatalog> loadBundled() async {
    final raw = await _assetBundle.loadString(bundledAssetPath);
    return ProviderGuideCatalog.fromJsonString(raw);
  }

  /// Loads the bundled catalog and optionally attempts a safe remote refresh.
  ///
  /// Any network failure, unsafe URL, or schema validation failure silently
  /// falls back to the validated bundled copy.
  Future<GuideLoadResult> loadCatalog({bool refreshRemote = true}) async {
    final loaded = await loadValidatedGuideJson<ProviderGuideCatalog>(
      assetBundle: _assetBundle,
      assetPath: bundledAssetPath,
      parse: ProviderGuideCatalog.fromJsonString,
      fetcher: _remoteFetcher,
      remoteUri: remoteUri,
      refreshRemote: refreshRemote,
    );
    return GuideLoadResult(
      catalog: loaded.value,
      fromRemote: loaded.fromRemote,
    );
  }
}
