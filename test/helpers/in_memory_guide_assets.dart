import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:inbox_reset/inbox_reset.dart';

/// Asset bundle serving strings from memory (no file I/O in widget tests).
final class InMemoryAssetBundle extends CachingAssetBundle {
  /// Creates an [InMemoryAssetBundle] over [assets] (asset key -> text).
  InMemoryAssetBundle(this.assets);

  /// Asset key -> text.
  final Map<String, String> assets;

  @override
  Future<ByteData> load(String key) async {
    final text = assets[key];
    if (text == null) {
      throw StateError('Unknown asset $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}

/// Minimal Public Suffix List for tests.
const String testPublicSuffixList = 'com\nuk\nco.uk\nexample\n';

/// Fake deletion guides: one verified, one unverified "Contact support".
final String testDeletionGuidesJson = jsonEncode(<String, Object?>{
  'schemaVersion': 1,
  'guides': <Object?>[
    <String, Object?>{
      'platform': 'StreamFlix',
      'slug': 'streamflix',
      'domains': <String>['streamflix.com'],
      'description': 'Delete your StreamFlix account.',
      'officialUrl': 'https://help.streamflix.com/delete-account',
      'steps': <String>[
        'Open Account settings.',
        'Select Delete account.',
        'Confirm from the email you receive.',
      ],
      'difficulty': 'Easy',
      'warnings': <String, Object?>{
        'exportDataFirst': true,
        'cancelPaidSubscriptions': true,
        'gracePeriod': 'You can cancel within 30 days.',
      },
      'verified': true,
      'lastVerified': '2026-11-20',
    },
    <String, Object?>{
      'platform': 'ShopNow',
      'slug': 'shopnow',
      'domains': <String>['shopnow.co.uk'],
      'description': 'Close your ShopNow account.',
      'officialUrl': null,
      'steps': <String>['Sign in.', 'Contact ShopNow support.'],
      'difficulty': 'Contact support',
      'warnings': <String, Object?>{
        'exportDataFirst': true,
        'cancelPaidSubscriptions': false,
        'gracePeriod': null,
      },
      'verified': false,
      'lastVerified': '2026-11-28',
      'note': 'The official page has not been confirmed yet.',
    },
  ],
});

/// Deletion guide repository backed by in-memory assets.
DeletionGuideRepository testDeletionGuideRepository() =>
    DeletionGuideRepository(
      assetBundle: InMemoryAssetBundle(<String, String>{
        DeletionGuideRepository.publicSuffixAssetPath: testPublicSuffixList,
        DeletionGuideRepository.bundledAssetPath: testDeletionGuidesJson,
      }),
    );
