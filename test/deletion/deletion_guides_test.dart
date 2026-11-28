import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

final PublicSuffixList _psl = PublicSuffixList.parse(
  File('assets/psl/public_suffix_list.dat').readAsStringSync(),
);
final String _bundledRaw =
    File('assets/guides/deletion-guides.json').readAsStringSync();

/// A guide entry that passes validation; tests break one rule at a time.
Map<String, dynamic> _validGuide() => <String, dynamic>{
      'platform': 'Example',
      'slug': 'example',
      'domains': <String>['example.com'],
      'description': 'Delete your Example account.',
      'officialUrl': 'https://help.example.com/delete',
      'steps': <String>['Open settings.', 'Delete the account.'],
      'difficulty': 'Easy',
      'warnings': <String, dynamic>{
        'exportDataFirst': true,
        'cancelPaidSubscriptions': false,
        'gracePeriod': null,
      },
      'verified': false,
      'lastVerified': '2026-11-28',
    };

DeletionGuideCatalog _parse(List<Map<String, dynamic>> guides) =>
    DeletionGuideCatalog.fromJsonString(
      jsonEncode(<String, dynamic>{'schemaVersion': 1, 'guides': guides}),
      _psl,
    );

final class _AssetsFromDisk extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

final class _StubFetcher implements GuideRemoteFetcher {
  _StubFetcher(this.body);
  final String? body;
  final List<Uri> requested = <Uri>[];
  @override
  Future<String?> fetchJson(Uri uri) async {
    requested.add(uri);
    return body;
  }
}

void main() {
  group('PublicSuffixList', () {
    test('loads the bundled list', () {
      expect(_psl.ruleCount, greaterThan(9000));
    });

    test('registrable domains', () {
      const cases = <String, String?>{
        'amazon.com': 'amazon.com',
        'mail.amazon.com': 'amazon.com',
        'a.b.c.amazon.com': 'amazon.com',
        'mail.amazon.co.uk': 'amazon.co.uk',
        'marketplace.amazon.in': 'amazon.in',
        'deals.amazon.com.au': 'amazon.com.au',
        'AMAZON.COM.': 'amazon.com',
        'co.uk': null, // a public suffix itself
        'com': null,
        'www.ck': 'www.ck', // exception rule !www.ck
        'shop.foo.ck': 'shop.foo.ck', // wildcard rule *.ck
        'mysite.github.io': 'mysite.github.io', // private section
        'amazon.com.evil.example': 'evil.example',
        'not a host': null,
        'user@amazon.com': null,
        '': null,
      };
      cases.forEach((host, expected) {
        expect(_psl.registrableDomain(host), expected, reason: host);
      });
    });
  });

  group('DeletionGuideMatcher', () {
    final matcher = DeletionGuideMatcher(
      DeletionGuideCatalog.fromJsonString(_bundledRaw, _psl),
      _psl,
    );

    test('matches the registrable domain, including subdomains', () {
      const cases = <String, String>{
        'amazon.com': 'amazon',
        'mail.amazon.com': 'amazon',
        'shipment-tracking.amazon.in': 'amazon',
        'marketplace.amazon.co.uk': 'amazon',
        'auto-confirm@amazon.in': 'amazon',
        'Store-News@Amazon.de': 'amazon',
        'notification.facebookmail.com': 'facebook',
        'info.twitter.com': 'x',
        'no-reply@spotify.com': 'spotify',
        'noreply.swiggy.in': 'swiggy',
      };
      cases.forEach((sender, slug) {
        expect(matcher.match(sender)?.slug, slug, reason: sender);
      });
    });

    test('never matches look-alikes', () {
      for (final sender in <String>[
        'amazon-deals.example',
        'amazon.com.evil.example',
        'mail.amazon.com.evil.example',
        'evilamazon.com',
        'amazon.com-login.example',
        'secure-amazon.com',
        'amazon.co', // different registrable domain
        'amazonaws.com',
        'spotify.com.phish.example',
        'fakespotify.com',
        'facebook.com.example',
        'xx.com',
        'co.uk',
        '',
      ]) {
        expect(matcher.match(sender), isNull, reason: sender);
      }
    });
  });

  group('DeletionGuideCatalog validation', () {
    test('the bundled file is valid and every entry starts unverified', () {
      final catalog = DeletionGuideCatalog.fromJsonString(_bundledRaw, _psl);
      expect(catalog.guides.length, inInclusiveRange(20, 30));
      expect(catalog.guides.every((g) => !g.verified), isTrue);
      expect(catalog.verifiedGuides, isEmpty);
      for (final guide in catalog.guides) {
        if (guide.officialUrl == null) {
          expect(
            guide.difficulty,
            DeletionDifficulty.contactSupport,
            reason: guide.slug,
          );
          expect(guide.note, isNotNull, reason: guide.slug);
        }
      }
    });

    test('accepts a valid entry', () {
      expect(
        _parse(<Map<String, dynamic>>[_validGuide()]).guides,
        hasLength(1),
      );
    });

    final rejections = <String, void Function(Map<String, dynamic>)>{
      'unknown field': (g) => g['extra'] = 1,
      'bad slug': (g) => g['slug'] = 'Bad Slug',
      'empty steps': (g) => g['steps'] = <String>[],
      'bad difficulty': (g) => g['difficulty'] = 'Trivial',
      'bad date': (g) => g['lastVerified'] = '2026-13-40',
      'non-date': (g) => g['lastVerified'] = 'yesterday',
      'verified not bool': (g) => g['verified'] = 'no',
      'public suffix as domain': (g) => g['domains'] = <String>['co.uk'],
      'subdomain as domain': (g) => g['domains'] = <String>['mail.example.com'],
      'uppercase domain': (g) => g['domains'] = <String>['Example.com'],
      'http URL': (g) => g['officialUrl'] = 'http://help.example.com/delete',
      'URL with credentials': (g) =>
          g['officialUrl'] = 'https://user:pw@example.com/delete',
      'URL on another domain': (g) =>
          g['officialUrl'] = 'https://example.com.evil.example/delete',
      'missing officialUrl key': (g) => g.remove('officialUrl'),
      'null URL but not Contact support': (g) => g['officialUrl'] = null,
      'null URL without a note': (g) => g
        ..['officialUrl'] = null
        ..['difficulty'] = 'Contact support',
      'missing gracePeriod key': (g) =>
          (g['warnings'] as Map<String, dynamic>).remove('gracePeriod'),
      'warnings not bool': (g) =>
          (g['warnings'] as Map<String, dynamic>)['exportDataFirst'] = 'yes',
    };
    rejections.forEach((name, breakIt) {
      test('rejects: $name', () {
        final guide = _validGuide();
        breakIt(guide);
        expect(
          () => _parse(<Map<String, dynamic>>[guide]),
          throwsA(isA<DeletionGuideSchemaException>()),
        );
      });
    });

    test('rejects duplicate slugs and domains claimed twice', () {
      expect(
        () => _parse(<Map<String, dynamic>>[_validGuide(), _validGuide()]),
        throwsA(isA<DeletionGuideSchemaException>()),
      );
      final other = _validGuide()..['slug'] = 'other';
      expect(
        () => _parse(<Map<String, dynamic>>[_validGuide(), other]),
        throwsA(isA<DeletionGuideSchemaException>()),
      );
    });

    test('rejects a wrong schemaVersion and non-JSON', () {
      expect(
        () => DeletionGuideCatalog.fromJsonString(
          jsonEncode(<String, dynamic>{
            'schemaVersion': 2,
            'guides': <Object>[_validGuide()],
          }),
          _psl,
        ),
        throwsA(isA<DeletionGuideSchemaException>()),
      );
      expect(
        () => DeletionGuideCatalog.fromJsonString('<html>', _psl),
        throwsA(isA<DeletionGuideSchemaException>()),
      );
    });

    test('the JSON Schema and the validator agree on fields and enums', () {
      final schema = jsonDecode(
        File('assets/guides/deletion-guides.schema.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final guide = (schema[r'$defs'] as Map<String, dynamic>)['guide']
          as Map<String, dynamic>;
      final properties = (guide['properties'] as Map<String, dynamic>).keys;
      expect(properties.toSet(), _validGuide().keys.toSet()..add('note'));
      expect(
        ((guide['properties'] as Map<String, dynamic>)['difficulty']
            as Map<String, dynamic>)['enum'],
        DeletionDifficulty.values.map((d) => d.jsonValue).toList(),
      );
      expect(
        (guide['required'] as List<dynamic>).toSet(),
        _validGuide().keys.toSet(),
      );
    });
  });

  group('DeletionGuideRepository remote refresh', () {
    final remote = Uri.parse('https://guides.example/v1/deletion-guides.json');

    String remoteDoc(Map<String, dynamic> guide) => jsonEncode(
          <String, dynamic>{
            'schemaVersion': 1,
            'guides': <Object>[guide],
          },
        );

    test('uses valid remote data, requested without user data', () async {
      final fetcher = _StubFetcher(remoteDoc(_validGuide()));
      final library = await DeletionGuideRepository(
        assetBundle: _AssetsFromDisk(),
        remoteFetcher: fetcher,
        remoteUri: remote,
      ).load();
      expect(library.fromRemote, isTrue);
      expect(library.catalog.guides.single.slug, 'example');
      expect(fetcher.requested, <Uri>[remote]);
      expect(fetcher.requested.single.hasQuery, isFalse);
    });

    test('rejects remote data that fails validation', () async {
      final bad = _validGuide()..['officialUrl'] = 'https://phish.example/x';
      final library = await DeletionGuideRepository(
        assetBundle: _AssetsFromDisk(),
        remoteFetcher: _StubFetcher(remoteDoc(bad)),
        remoteUri: remote,
      ).load();
      expect(library.fromRemote, isFalse);
      expect(library.catalog.guides.length, greaterThan(20));
    });

    test('falls back on network failure or an unsafe URL', () async {
      final failing = await DeletionGuideRepository(
        assetBundle: _AssetsFromDisk(),
        remoteFetcher: _StubFetcher(null),
        remoteUri: remote,
      ).load();
      expect(failing.fromRemote, isFalse);

      final fetcher = _StubFetcher(remoteDoc(_validGuide()));
      final unsafe = await DeletionGuideRepository(
        assetBundle: _AssetsFromDisk(),
        remoteFetcher: fetcher,
        remoteUri: Uri.parse('https://guides.example/g.json?user=me'),
      ).load();
      expect(unsafe.fromRemote, isFalse);
      expect(fetcher.requested, isEmpty);
    });
  });
}
