import 'dart:convert';

import 'deletion_guide.dart';
import 'guide_feedback_links.dart';

/// Builds the static account-deletion guide site.
///
/// Pure Dart: returns relative file path -> file content, so it can be
/// tested without file I/O (`tool/build_guide_site.dart` writes the files).
///
/// - Only guides with `verified: true` get a page. Unverified guides never
///   appear anywhere on the site (pages, index, sitemap).
/// - No cookies, trackers, analytics or third-party scripts: a strict
///   Content-Security-Policy allows no scripts at all. The HowTo structured
///   data is a JSON-LD data block, which browsers never execute.
/// - App store links are placeholders until the app is published.
Map<String, String> buildGuideSite(
  DeletionGuideCatalog catalog, {
  required Uri baseUrl,
}) {
  final base = baseUrl.toString().endsWith('/')
      ? baseUrl.toString()
      : '${baseUrl.toString()}/';
  final verified = catalog.verifiedGuides.toList()
    ..sort(
      (a, b) => a.platform.toLowerCase().compareTo(b.platform.toLowerCase()),
    );

  final files = <String, String>{
    'index.html': _indexPage(verified, base),
    'robots.txt': 'User-agent: *\nAllow: /\n\nSitemap: ${base}sitemap.xml\n',
    'sitemap.xml': _sitemap(verified, base),
    // Serve files as-is on GitHub Pages (no Jekyll processing).
    '.nojekyll': '',
  };
  for (final guide in verified) {
    files['guides/${guide.slug}/index.html'] = _guidePage(guide, base);
  }
  return files;
}

/// Site path of a guide page.
String guidePagePath(DeletionGuide guide) => 'guides/${guide.slug}/';

const String _siteName = 'Off My List';

const String _styles = '''
:root{color-scheme:light dark;--fg:#1b1c1b;--muted:#4a4f4c;--accent:#0f6b5e;--bg:#f6faf8;--card:#fff}
@media (prefers-color-scheme:dark){:root{--fg:#e3e6e4;--muted:#b6bdb9;--accent:#7fd6c3;--bg:#121614;--card:#1b201e}}
body{margin:0;font:16px/1.55 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:var(--fg);background:var(--bg)}
main{max-width:46rem;margin:0 auto;padding:1.5rem 1.25rem 3rem}
a{color:var(--accent)}
.card{background:var(--card);border-radius:12px;padding:1rem 1.25rem;margin:1rem 0}
.muted{color:var(--muted)}
.badge{display:inline-block;border-radius:6px;padding:.1rem .5rem;border:1px solid currentColor;font-size:.9rem}
ol li{margin:.4rem 0}
footer{margin-top:2.5rem;font-size:.9rem;color:var(--muted)}
''';

/// Escapes text content (& < >); slashes stay as they are.
String _escape(String value) =>
    const HtmlEscape(HtmlEscapeMode.element).convert(value);

/// Escapes attribute values (& < > ").
String _attr(String value) =>
    const HtmlEscape(HtmlEscapeMode.attribute).convert(value);

String _page({
  required String title,
  required String description,
  required String canonical,
  required String body,
  String? jsonLd,
}) {
  final structured = jsonLd == null
      ? ''
      // A data block. Every "<" is written as \u003c (still valid JSON),
      // so guide text can never open or close an element inside it.
      : '<script type="application/ld+json">'
          '${jsonLd.replaceAll('<', r'\u003c')}</script>\n';
  return '''
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self'; base-uri 'none'; form-action 'none'">
<meta name="referrer" content="no-referrer">
<title>${_escape(title)}</title>
<meta name="description" content="${_attr(description)}">
<link rel="canonical" href="${_attr(canonical)}">
<style>$_styles</style>
$structured</head>
<body>
<main>
$body
<footer>
<p>$_siteName: no cookies, no trackers, no third-party scripts.</p>
<p>Get the app: <span class="muted">App Store link coming soon</span> · <span class="muted">Google Play link coming soon</span></p>
</footer>
</main>
</body>
</html>
''';
}

String _difficulty(DeletionGuide guide) => guide.difficulty.jsonValue;

String _guidePage(DeletionGuide guide, String base) {
  final canonical = '$base${guidePagePath(guide)}';
  final title = 'How to delete your ${guide.platform} account';
  final warnings = <String>[
    if (guide.warnings.exportDataFirst)
      'Download a copy of your data first. Deleting an account usually '
          "can't be undone.",
    if (guide.warnings.cancelPaidSubscriptions)
      'Cancel paid subscriptions first. Deleting the account may not stop '
          'billing.',
    if (guide.warnings.gracePeriod case final grace?) grace,
  ];
  final official = guide.officialUrl;
  final jsonLd = jsonEncode(<String, Object?>{
    '@context': 'https://schema.org',
    '@type': 'HowTo',
    'name': title,
    'description': guide.description,
    'dateModified': guide.lastVerifiedIso,
    'url': canonical,
    'step': <Object?>[
      for (var i = 0; i < guide.steps.length; i++)
        <String, Object?>{
          '@type': 'HowToStep',
          'position': i + 1,
          'text': guide.steps[i],
        },
    ],
  });

  final body = StringBuffer()
    ..writeln('<p><a href="$base">← All guides</a></p>')
    ..writeln('<h1>${_escape(title)}</h1>')
    ..writeln('<p>${_escape(guide.description)}</p>')
    ..writeln(
      '<p><span class="badge">Difficulty: ${_escape(_difficulty(guide))}'
      '</span> <span class="muted">Last verified '
      '<time datetime="${guide.lastVerifiedIso}">${guide.lastVerifiedIso}'
      '</time></span></p>',
    );
  if (warnings.isNotEmpty) {
    body
      ..writeln('<section class="card"><h2>Before you delete</h2><ul>')
      ..writeAll(warnings.map((w) => '<li>${_escape(w)}</li>\n'))
      ..writeln('</ul></section>');
  }
  body
    ..writeln('<section><h2>Steps</h2><ol>')
    ..writeAll(guide.steps.map((s) => '<li>${_escape(s)}</li>\n'))
    ..writeln('</ol></section>');
  if (guide.note case final note?) {
    body.writeln('<p class="muted">${_escape(note)}</p>');
  }
  if (official != null) {
    body.writeln(
      '<p><a href="${_attr(official.toString())}" rel="noopener noreferrer">'
      'Open the official ${_escape(guide.platform)} page '
      '(${_escape(official.host)})</a></p>',
    );
  }
  final report = GuideFeedbackLinks.reportOutdated(guide).toString();
  body.writeln(
    '<p><a href="${_attr(report)}" rel="noopener noreferrer">'
    'Report an outdated guide</a></p>',
  );

  return _page(
    title: '$title · $_siteName',
    description: guide.description,
    canonical: canonical,
    body: body.toString(),
    jsonLd: jsonLd,
  );
}

String _indexPage(List<DeletionGuide> verified, String base) {
  final body = StringBuffer()
    ..writeln('<h1>Account deletion guides</h1>')
    ..writeln(
      '<p>Step-by-step guides to delete your accounts, checked by a person. '
      'From $_siteName, the private inbox clean-up app.</p>',
    );
  if (verified.isEmpty) {
    body.writeln('<p class="muted">Verified guides are coming soon.</p>');
  } else {
    body.writeln('<ul>');
    for (final guide in verified) {
      body.writeln(
        '<li><a href="$base${guidePagePath(guide)}">'
        '${_escape(guide.platform)}</a> '
        '<span class="muted">· ${_escape(_difficulty(guide))}</span></li>',
      );
    }
    body.writeln('</ul>');
  }
  return _page(
    title: 'Account deletion guides · $_siteName',
    description: 'Step-by-step guides to delete your online accounts.',
    canonical: base,
    body: body.toString(),
  );
}

String _sitemap(List<DeletionGuide> verified, String base) {
  final out = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">')
    ..writeln('<url><loc>${_escape(base)}</loc></url>');
  for (final guide in verified) {
    out.writeln(
      '<url><loc>${_escape('$base${guidePagePath(guide)}')}</loc>'
      '<lastmod>${guide.lastVerifiedIso}</lastmod></url>',
    );
  }
  out.writeln('</urlset>');
  return out.toString();
}
