import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

final PublicSuffixList _psl = PublicSuffixList.parse(
  File('assets/psl/public_suffix_list.dat').readAsStringSync(),
);

DeletionGuideCatalog _bundled() => DeletionGuideCatalog.fromJsonString(
      File('assets/guides/deletion-guides.json').readAsStringSync(),
      _psl,
    );

Map<String, Object?> _guide(String slug, {required bool verified}) =>
    <String, Object?>{
      'platform': 'Plat <$slug>',
      'slug': slug,
      'domains': <String>['$slug.com'],
      'description': 'Delete your "$slug" account & data. <script>x()</script>',
      'officialUrl': 'https://help.$slug.com/delete?a=1&b=2',
      'steps': <String>['Open </script> settings.', 'Delete it.'],
      'difficulty': 'Medium',
      'warnings': <String, Object?>{
        'exportDataFirst': true,
        'cancelPaidSubscriptions': true,
        'gracePeriod': '14 days to change your mind.',
      },
      'verified': verified,
      'lastVerified': '2026-11-20',
    };

DeletionGuideCatalog _mixed() => DeletionGuideCatalog.fromJsonString(
      jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'guides': <Object?>[
          _guide('checked', verified: true),
          _guide('drafted', verified: false),
        ],
      }),
      _psl,
    );

final Uri _base = Uri.parse('https://guides.example/site/');

void main() {
  group('buildGuideSite', () {
    test('today: no guide is verified, so no guide page is generated', () {
      final files = buildGuideSite(_bundled(), baseUrl: _base);
      expect(
        files.keys.toSet(),
        <String>{'index.html', 'robots.txt', 'sitemap.xml', '.nojekyll'},
      );
      expect(files['index.html'], contains('Verified guides are coming soon'));
      for (final guide in _bundled().guides) {
        final path = 'guides/${guide.slug}/';
        expect(files['index.html'], isNot(contains(path)));
        expect(files['sitemap.xml'], isNot(contains(path)));
      }
    });

    test('unverified entries never produce a page or a link', () {
      final files = buildGuideSite(_mixed(), baseUrl: _base);
      expect(files.containsKey('guides/checked/index.html'), isTrue);
      expect(files.keys.where((k) => k.contains('drafted')), isEmpty);
      for (final content in files.values) {
        expect(content, isNot(contains('drafted')));
      }
    });

    test('a guide page has the required content and HowTo markup', () {
      final page = buildGuideSite(
        _mixed(),
        baseUrl: _base,
      )['guides/checked/index.html']!;
      expect(page, contains('How to delete your Plat &lt;checked&gt; account'));
      expect(page, contains('Last verified'));
      expect(page, contains('2026-11-20'));
      expect(page, contains('14 days to change your mind.'));
      expect(page, contains('Report an outdated guide'));
      expect(page, contains('github.com/Pranjal243/no-more-spam/issues/new'));
      expect(page, contains('App Store link coming soon'));
      expect(
        page,
        contains('<link rel="canonical" '
            'href="https://guides.example/site/guides/checked/">'),
      );

      final ld = RegExp(
        r'<script type="application/ld\+json">(.*?)</script>',
        dotAll: true,
      ).firstMatch(page)!.group(1)!;
      final howTo =
          jsonDecode(ld.replaceAll(r'<\/', '</')) as Map<String, dynamic>;
      expect(howTo['@type'], 'HowTo');
      expect((howTo['step'] as List<dynamic>).length, 2);
      expect(howTo['dateModified'], '2026-11-20');
    });

    test('text is escaped; no scripts, cookies or third-party requests', () {
      final files = buildGuideSite(_mixed(), baseUrl: _base);
      for (final entry in files.entries) {
        final html = entry.value;
        // The only <script> is the JSON-LD data block; no executable script.
        final scripts = RegExp('<script[^>]*>').allMatches(html);
        for (final tag in scripts) {
          expect(
            tag.group(0),
            '<script type="application/ld+json">',
            reason: entry.key,
          );
        }
        expect(html, isNot(contains('x()</script>')), reason: entry.key);
        expect(html, isNot(contains('document.cookie')), reason: entry.key);
        expect(
          html.toLowerCase(),
          isNot(contains('set-cookie')),
          reason: entry.key,
        );
        expect(html, isNot(contains(' src=')), reason: entry.key);
        expect(html, isNot(contains('<iframe')), reason: entry.key);
        if (entry.key.endsWith('.html')) {
          expect(html, contains("default-src 'none'"));
        }
      }
      final page = files['guides/checked/index.html']!;
      expect(page, contains('&lt;script&gt;x()&lt;/script&gt;'));
    });

    test('index, sitemap and robots list only verified guides', () {
      final files = buildGuideSite(_mixed(), baseUrl: _base);
      expect(
        files['index.html'],
        contains('href="https://guides.example/site/guides/checked/"'),
      );
      expect(
        files['sitemap.xml'],
        contains('<loc>https://guides.example/site/guides/checked/</loc>'),
      );
      expect(
        files['robots.txt'],
        contains('Sitemap: https://guides.example/site/sitemap.xml'),
      );
    });
  });

  test('tool/verification_checklist.md is up to date with the JSON', () {
    expect(
      File('tool/verification_checklist.md').readAsStringSync(),
      buildVerificationChecklist(_bundled()),
      reason: 'Run: dart run tool/build_verification_checklist.dart',
    );
  });
}
