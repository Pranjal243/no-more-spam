import 'dart:convert';

import 'public_suffix_list.dart';

/// Raised when deletion guide data does not satisfy the schema
/// (`assets/guides/deletion-guides.schema.json`).
final class DeletionGuideSchemaException implements Exception {
  /// Creates a [DeletionGuideSchemaException].
  const DeletionGuideSchemaException(this.message);

  /// What is wrong (never contains user data).
  final String message;

  @override
  String toString() => 'DeletionGuideSchemaException: $message';
}

/// How hard deleting the account is.
enum DeletionDifficulty {
  /// A few self-service steps.
  easy('Easy'),

  /// Several steps or settings to find.
  medium('Medium'),

  /// Long or confusing self-service flow.
  hard('Hard'),

  /// No confirmed self-service page: contact support.
  contactSupport('Contact support');

  const DeletionDifficulty(this.jsonValue);

  /// Value used in the JSON file.
  final String jsonValue;

  /// Parses [value]; `null` when unknown.
  static DeletionDifficulty? fromJson(Object? value) {
    for (final difficulty in values) {
      if (difficulty.jsonValue == value) {
        return difficulty;
      }
    }
    return null;
  }
}

/// Warnings shown before the steps.
final class DeletionWarnings {
  /// Creates [DeletionWarnings].
  const DeletionWarnings({
    required this.exportDataFirst,
    required this.cancelPaidSubscriptions,
    this.gracePeriod,
  });

  /// Download your data first: deletion is usually irreversible.
  final bool exportDataFirst;

  /// Cancel paid subscriptions first: deleting may not stop billing.
  final bool cancelPaidSubscriptions;

  /// Grace period text (for example: "You can cancel within 30 days").
  final String? gracePeriod;

  /// Serializes to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'exportDataFirst': exportDataFirst,
        'cancelPaidSubscriptions': cancelPaidSubscriptions,
        'gracePeriod': gracePeriod,
      };
}

/// Account-deletion guide for one platform.
final class DeletionGuide {
  /// Creates a [DeletionGuide].
  const DeletionGuide({
    required this.platform,
    required this.slug,
    required this.domains,
    required this.description,
    required this.officialUrl,
    required this.steps,
    required this.difficulty,
    required this.warnings,
    required this.verified,
    required this.lastVerified,
    this.note,
  });

  /// Platform name shown to people (for example "Spotify").
  final String platform;

  /// URL-safe identifier (for example "spotify").
  final String slug;

  /// Registrable domains the platform sends mail from (for example
  /// `spotify.com`). Senders match on their registrable domain only.
  final List<String> domains;

  /// One-sentence description.
  final String description;

  /// Official deletion or settings page (HTTPS, on one of [domains]), or
  /// `null` when not confirmed.
  final Uri? officialUrl;

  /// Steps in order (numbered when shown).
  final List<String> steps;

  /// How hard deletion is.
  final DeletionDifficulty difficulty;

  /// Warnings shown before the steps.
  final DeletionWarnings warnings;

  /// `true` only after a person has checked the steps and URL.
  final bool verified;

  /// Date the entry was last checked (or drafted, while unverified).
  final DateTime lastVerified;

  /// Optional note (required when [officialUrl] is `null`).
  final String? note;

  /// `lastVerified` as `YYYY-MM-DD`.
  String get lastVerifiedIso => _isoDate(lastVerified);

  /// Serializes to the JSON shape of `deletion-guides.json`.
  Map<String, Object?> toJson() => <String, Object?>{
        'platform': platform,
        'slug': slug,
        'domains': domains,
        'description': description,
        'officialUrl': officialUrl?.toString(),
        'steps': steps,
        'difficulty': difficulty.jsonValue,
        'warnings': warnings.toJson(),
        'verified': verified,
        'lastVerified': lastVerifiedIso,
        if (note != null) 'note': note,
      };
}

/// Validated set of deletion guides.
final class DeletionGuideCatalog {
  DeletionGuideCatalog._(this.schemaVersion, this.guides);

  /// Parses and validates [raw] JSON against the schema rules. Domain
  /// patterns are checked with [suffixes] (each must be a registrable
  /// domain). Throws [DeletionGuideSchemaException] on any violation.
  factory DeletionGuideCatalog.fromJsonString(
    String raw,
    PublicSuffixList suffixes,
  ) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const DeletionGuideSchemaException('Not valid JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const DeletionGuideSchemaException('Root must be an object.');
    }
    _onlyKeys(decoded, const {'schemaVersion', 'guides'}, 'root');
    if (decoded['schemaVersion'] != supportedSchemaVersion) {
      throw const DeletionGuideSchemaException(
        'Unsupported schemaVersion.',
      );
    }
    final rawGuides = decoded['guides'];
    if (rawGuides is! List<dynamic> || rawGuides.isEmpty) {
      throw const DeletionGuideSchemaException(
        'guides must be a non-empty list.',
      );
    }
    final guides = <DeletionGuide>[];
    final slugs = <String>{};
    final claimedDomains = <String>{};
    for (final entry in rawGuides) {
      final guide = _parseGuide(entry, suffixes);
      if (!slugs.add(guide.slug)) {
        throw DeletionGuideSchemaException('Duplicate slug "${guide.slug}".');
      }
      for (final domain in guide.domains) {
        if (!claimedDomains.add(domain)) {
          throw DeletionGuideSchemaException(
            'Domain "$domain" is claimed by more than one guide.',
          );
        }
      }
      guides.add(guide);
    }
    return DeletionGuideCatalog._(
      supportedSchemaVersion,
      List<DeletionGuide>.unmodifiable(guides),
    );
  }

  /// Supported `schemaVersion`.
  static const int supportedSchemaVersion = 1;

  /// Schema version of the data.
  final int schemaVersion;

  /// Guides in file order.
  final List<DeletionGuide> guides;

  /// Verified guides only (the site generator publishes nothing else).
  List<DeletionGuide> get verifiedGuides =>
      guides.where((g) => g.verified).toList(growable: false);

  static final RegExp _slugPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
  static final RegExp _hostPattern = RegExp(
    r'^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
  );
  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static const Set<String> _guideKeys = <String>{
    'platform',
    'slug',
    'domains',
    'description',
    'officialUrl',
    'steps',
    'difficulty',
    'warnings',
    'verified',
    'lastVerified',
    'note',
  };

  static DeletionGuide _parseGuide(Object? entry, PublicSuffixList suffixes) {
    if (entry is! Map<String, dynamic>) {
      throw const DeletionGuideSchemaException('Each guide must be an object.');
    }
    final slug = _string(entry, 'slug', maxLength: 60);
    if (!_slugPattern.hasMatch(slug)) {
      throw DeletionGuideSchemaException('Invalid slug "$slug".');
    }
    String where(String field) => '$slug.$field';
    _onlyKeys(entry, _guideKeys, slug);

    final platform = _string(entry, 'platform', maxLength: 80);
    final description = _string(entry, 'description', maxLength: 240);

    final rawDomains = entry['domains'];
    if (rawDomains is! List<dynamic> || rawDomains.isEmpty) {
      throw DeletionGuideSchemaException(
        '${where('domains')} must be a non-empty list.',
      );
    }
    final domains = <String>[];
    for (final raw in rawDomains) {
      if (raw is! String || !_hostPattern.hasMatch(raw)) {
        throw DeletionGuideSchemaException(
          '${where('domains')} has an invalid host.',
        );
      }
      // Patterns must be registrable domains (eTLD+1), never a public
      // suffix or a subdomain: matching is exact on registrable domains.
      if (suffixes.registrableDomain(raw) != raw) {
        throw DeletionGuideSchemaException(
          '${where('domains')}: "$raw" is not a registrable domain.',
        );
      }
      if (domains.contains(raw)) {
        throw DeletionGuideSchemaException(
          '${where('domains')} repeats "$raw".',
        );
      }
      domains.add(raw);
    }

    if (!entry.containsKey('officialUrl')) {
      throw DeletionGuideSchemaException(
        '${where('officialUrl')} is required (use null when unknown).',
      );
    }
    final rawUrl = entry['officialUrl'];
    Uri? officialUrl;
    if (rawUrl != null) {
      final parsed = rawUrl is String ? Uri.tryParse(rawUrl) : null;
      if (parsed == null ||
          parsed.scheme != 'https' ||
          parsed.host.isEmpty ||
          parsed.userInfo.isNotEmpty ||
          parsed.hasPort) {
        throw DeletionGuideSchemaException(
          '${where('officialUrl')} must be an https URL or null.',
        );
      }
      // Never point people to a third-party site.
      if (!domains.contains(suffixes.registrableDomain(parsed.host))) {
        throw DeletionGuideSchemaException(
          "${where('officialUrl')} must be on one of the platform's domains.",
        );
      }
      officialUrl = parsed;
    }

    final rawSteps = entry['steps'];
    if (rawSteps is! List<dynamic> ||
        rawSteps.isEmpty ||
        rawSteps.length > 20) {
      throw DeletionGuideSchemaException(
        '${where('steps')} must list 1 to 20 steps.',
      );
    }
    final steps = <String>[
      for (final step in rawSteps)
        if (step is String && step.trim().isNotEmpty && step.length <= 400)
          step.trim()
        else
          throw DeletionGuideSchemaException(
            '${where('steps')} entries must be non-empty text.',
          ),
    ];

    final difficulty = DeletionDifficulty.fromJson(entry['difficulty']);
    if (difficulty == null) {
      throw DeletionGuideSchemaException(
        '${where('difficulty')} must be Easy, Medium, Hard or Contact support.',
      );
    }

    final rawNote = entry['note'];
    if (rawNote != null && (rawNote is! String || rawNote.trim().isEmpty)) {
      throw DeletionGuideSchemaException('${where('note')} must be text.');
    }
    final note = (rawNote as String?)?.trim();
    if (officialUrl == null &&
        (difficulty != DeletionDifficulty.contactSupport || note == null)) {
      throw DeletionGuideSchemaException(
        '$slug: without officialUrl, difficulty must be "Contact support" '
        'and a note is required.',
      );
    }

    final rawWarnings = entry['warnings'];
    if (rawWarnings is! Map<String, dynamic>) {
      throw DeletionGuideSchemaException(
        '${where('warnings')} must be an object.',
      );
    }
    _onlyKeys(
      rawWarnings,
      const {'exportDataFirst', 'cancelPaidSubscriptions', 'gracePeriod'},
      where('warnings'),
    );
    if (!rawWarnings.containsKey('gracePeriod')) {
      throw DeletionGuideSchemaException(
        '${where('warnings')}.gracePeriod is required (use null).',
      );
    }
    final exportFirst = rawWarnings['exportDataFirst'];
    final cancelPaid = rawWarnings['cancelPaidSubscriptions'];
    final grace = rawWarnings['gracePeriod'];
    if (exportFirst is! bool ||
        cancelPaid is! bool ||
        (grace != null && (grace is! String || grace.trim().isEmpty))) {
      throw DeletionGuideSchemaException(
        '${where('warnings')} has invalid values.',
      );
    }

    final verified = entry['verified'];
    if (verified is! bool) {
      throw DeletionGuideSchemaException(
        '${where('verified')} must be a boolean.',
      );
    }

    final rawDate = entry['lastVerified'];
    final date = rawDate is String && _isoDatePattern.hasMatch(rawDate)
        ? DateTime.tryParse('${rawDate}T00:00:00Z')
        : null;
    if (date == null || _isoDate(date) != rawDate) {
      throw DeletionGuideSchemaException(
        '${where('lastVerified')} must be a YYYY-MM-DD date.',
      );
    }

    return DeletionGuide(
      platform: platform,
      slug: slug,
      domains: List<String>.unmodifiable(domains),
      description: description,
      officialUrl: officialUrl,
      steps: List<String>.unmodifiable(steps),
      difficulty: difficulty,
      warnings: DeletionWarnings(
        exportDataFirst: exportFirst,
        cancelPaidSubscriptions: cancelPaid,
        gracePeriod: (grace as String?)?.trim(),
      ),
      verified: verified,
      lastVerified: date,
      note: note,
    );
  }

  static String _string(
    Map<String, dynamic> json,
    String key, {
    required int maxLength,
  }) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty || value.length > maxLength) {
      throw DeletionGuideSchemaException(
        '"$key" must be text of at most $maxLength characters.',
      );
    }
    return value.trim();
  }

  static void _onlyKeys(
    Map<String, dynamic> json,
    Set<String> allowed,
    String where,
  ) {
    for (final key in json.keys) {
      if (!allowed.contains(key)) {
        throw DeletionGuideSchemaException('$where: unknown field "$key".');
      }
    }
  }
}

String _isoDate(DateTime date) {
  final utc = date.toUtc();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-'
      '${two(utc.day)}';
}
