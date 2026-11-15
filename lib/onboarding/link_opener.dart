import 'package:url_launcher/url_launcher.dart';

/// Abstraction for opening HTTPS provider security pages inside an in-app tab.
abstract interface class LinkOpener {
  /// Opens [url] in an in-app browser tab, returning `true` if launched.
  Future<bool> openInAppBrowser(Uri url);
}

/// Default [LinkOpener] backed by `url_launcher`'s `inAppBrowserView` mode.
final class UrlLauncherLinkOpener implements LinkOpener {
  /// Creates a [UrlLauncherLinkOpener].
  const UrlLauncherLinkOpener();

  @override
  Future<bool> openInAppBrowser(Uri url) async {
    if (url.scheme.toLowerCase() != 'https' || url.host.isEmpty) {
      return false;
    }
    try {
      return await launchUrl(url, mode: LaunchMode.inAppBrowserView);
    } on Object catch (_) {
      return false;
    }
  }
}
