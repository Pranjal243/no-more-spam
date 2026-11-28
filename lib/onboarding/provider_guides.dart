import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Supported step kinds inside a provider onboarding guide.
enum GuideStepType {
  /// Plain-language informational step.
  info,

  /// Action step that opens a provider's security page in an in-app browser.
  openUrl,

  /// Expandable troubleshooting checklist step.
  troubleshoot,

  /// Final credential entry and connection-testing step.
  input,
}

/// Thrown when bundled or remote `provider_guides.json` fails schema checks.
final class GuideSchemaException implements Exception {
  /// Creates a [GuideSchemaException] describing why validation failed.
  const GuideSchemaException(this.message);

  /// Safe diagnostic reason describing the schema violation.
  final String message;

  @override
  String toString() => 'GuideSchemaException: $message';
}

/// IMAP connection parameters declared in a provider guide entry.
@immutable
final class GuideImapPreset {
  /// Creates an immutable [GuideImapPreset].
  const GuideImapPreset({
    required this.host,
    required this.port,
    required this.useSsl,
  });

  /// Parses and validates a [GuideImapPreset] from [json].
  factory GuideImapPreset.fromJson(Map<String, dynamic> json) {
    final host = _requireNonEmptyString(json, 'host');
    final port = json['port'];
    if (port is! int || port < 1 || port > 65535) {
      throw const GuideSchemaException(
        'imapPreset.port must be an integer between 1 and 65535.',
      );
    }
    final useSsl = json['useSsl'];
    if (useSsl is! bool) {
      throw const GuideSchemaException('imapPreset.useSsl must be a boolean.');
    }
    // Credentials are only ever sent over TLS: a guide (bundled or remote)
    // can never switch a provider to plain-text IMAP.
    if (!useSsl) {
      throw const GuideSchemaException('imapPreset.useSsl must be true.');
    }
    return GuideImapPreset(host: host, port: port, useSsl: useSsl);
  }

  /// IMAPS server hostname (for example `imap.gmail.com`).
  final String host;

  /// IMAPS port (typically `993`).
  final int port;

  /// Whether TLS/SSL is required for connections.
  final bool useSsl;
}

/// Question-and-answer troubleshooting tip inside a provider guide.
@immutable
final class GuideTroubleshootItem {
  /// Creates a [GuideTroubleshootItem].
  const GuideTroubleshootItem({
    required this.question,
    required this.answer,
  });

  /// Parses and validates a [GuideTroubleshootItem] from [json].
  factory GuideTroubleshootItem.fromJson(Map<String, dynamic> json) {
    return GuideTroubleshootItem(
      question: _requireNonEmptyString(json, 'question'),
      answer: _requireNonEmptyString(json, 'answer'),
    );
  }

  /// Short problem headline shown on the collapsed tile.
  final String question;

  /// Plain-language fix guidance revealed when expanded.
  final String answer;
}

/// Per-provider instructions and deep link to revoke an app password.
@immutable
final class GuideCleanupSection {
  /// Creates a [GuideCleanupSection].
  const GuideCleanupSection({
    required this.title,
    required this.url,
    required this.urlLabel,
    required this.steps,
  });

  /// Parses and validates a [GuideCleanupSection] from [json].
  factory GuideCleanupSection.fromJson(Map<String, dynamic> json) {
    final title = _requireNonEmptyString(json, 'title');
    final url = _requireHttpsUri(json, 'url');
    final urlLabel = _requireNonEmptyString(json, 'urlLabel');
    final rawSteps = json['steps'];
    if (rawSteps is! List<dynamic> || rawSteps.isEmpty) {
      throw const GuideSchemaException(
        'cleanup.steps must be a non-empty list of strings.',
      );
    }
    final steps = <String>[];
    for (final item in rawSteps) {
      if (item is! String || item.trim().isEmpty) {
        throw const GuideSchemaException(
          'Each entry in cleanup.steps must be a non-empty string.',
        );
      }
      steps.add(item.trim());
    }
    return GuideCleanupSection(
      title: title,
      url: url,
      urlLabel: urlLabel,
      steps: List<String>.unmodifiable(steps),
    );
  }

  /// Section title for revoking the provider app password.
  final String title;

  /// HTTPS security management URL matching the onboarding deep link.
  final Uri url;

  /// Accessible button label for opening [url].
  final String urlLabel;

  /// Ordered cleanup steps for revoking access.
  final List<String> steps;
}

/// Single screen step within a guided provider setup flow.
@immutable
final class GuideStep {
  /// Creates a [GuideStep].
  const GuideStep({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.actionLabel,
    this.url,
    this.urlLabel,
    this.icon,
    this.troubleshootItems = const <GuideTroubleshootItem>[],
  });

  /// Parses and validates a [GuideStep] from [json].
  factory GuideStep.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json, 'id');
    final rawType = _requireNonEmptyString(json, 'type');
    final type = _parseStepType(rawType);
    final title = _requireNonEmptyString(json, 'title');
    final body = _requireNonEmptyString(json, 'body');
    final actionLabel = _requireNonEmptyString(json, 'actionLabel');
    final icon = _optionalString(json, 'icon');

    Uri? url;
    String? urlLabel;
    if (type == GuideStepType.openUrl) {
      url = _requireHttpsUri(json, 'url');
      urlLabel = _requireNonEmptyString(json, 'urlLabel');
    } else if (json.containsKey('url') && json['url'] != null) {
      url = _requireHttpsUri(json, 'url');
      urlLabel = _optionalString(json, 'urlLabel');
    }

    final troubleshootItems = <GuideTroubleshootItem>[];
    final rawItems = json['troubleshootItems'];
    if (rawItems != null) {
      if (rawItems is! List<dynamic>) {
        throw const GuideSchemaException(
          'step.troubleshootItems must be a list when present.',
        );
      }
      for (final item in rawItems) {
        if (item is! Map<String, dynamic>) {
          throw const GuideSchemaException(
            'Each troubleshoot item must be an object.',
          );
        }
        troubleshootItems.add(GuideTroubleshootItem.fromJson(item));
      }
    }

    final immutableTroubleshoot = List<GuideTroubleshootItem>.unmodifiable(
      troubleshootItems,
    );

    return GuideStep(
      id: id,
      type: type,
      title: title,
      body: body,
      actionLabel: actionLabel,
      url: url,
      urlLabel: urlLabel,
      icon: icon,
      troubleshootItems: immutableTroubleshoot,
    );
  }

  /// Stable step identifier.
  final String id;

  /// Step interaction kind.
  final GuideStepType type;

  /// Headline displayed on this wizard page.
  final String title;

  /// Plain-language instruction body (never uses screenshots).
  final String body;

  /// Primary navigation CTA label (such as `Done, next` or `Test connection`).
  final String actionLabel;

  /// Optional HTTPS link opened in an in-app browser tab on `openUrl` steps.
  final Uri? url;

  /// Button label for [url].
  final String? urlLabel;

  /// Simple Material icon token name mapped in UI.
  final String? icon;

  /// Expandable tips shown on `troubleshoot` steps.
  final List<GuideTroubleshootItem> troubleshootItems;

  static GuideStepType _parseStepType(String raw) {
    switch (raw) {
      case 'info':
        return GuideStepType.info;
      case 'openUrl':
        return GuideStepType.openUrl;
      case 'troubleshoot':
        return GuideStepType.troubleshoot;
      case 'input':
        return GuideStepType.input;
      default:
        throw GuideSchemaException('Unsupported step.type "$raw".');
    }
  }
}

/// Complete data-driven onboarding and cleanup guide for one mail provider.
@immutable
final class ProviderGuide {
  /// Creates a [ProviderGuide].
  const ProviderGuide({
    required this.id,
    required this.displayName,
    required this.imapPreset,
    required this.steps,
    required this.troubleshooting,
    required this.lastVerified,
    this.icon,
    this.supportedDomains = const <String>[],
    this.appPasswordExample,
    this.cleanup,
  });

  /// Parses and validates a [ProviderGuide] from [json].
  factory ProviderGuide.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json, 'id');
    final displayName = _requireNonEmptyString(json, 'displayName');
    final lastVerified = _requireVerifiedDate(json, 'lastVerified');
    final rawPreset = json['imapPreset'];
    if (rawPreset is! Map<String, dynamic>) {
      throw const GuideSchemaException('imapPreset must be an object.');
    }
    final imapPreset = GuideImapPreset.fromJson(rawPreset);

    final rawSteps = json['steps'];
    if (rawSteps is! List<dynamic> || rawSteps.isEmpty) {
      throw const GuideSchemaException(
        'steps must be a non-empty list of step objects.',
      );
    }
    final steps = <GuideStep>[];
    for (final rawStep in rawSteps) {
      if (rawStep is! Map<String, dynamic>) {
        throw const GuideSchemaException('Each step entry must be an object.');
      }
      steps.add(GuideStep.fromJson(rawStep));
    }
    if (steps.last.type != GuideStepType.input) {
      throw GuideSchemaException(
        'Guide "$id" must end with a step of type "input".',
      );
    }

    final rawTroubleshooting = json['troubleshooting'];
    if (rawTroubleshooting is! List<dynamic>) {
      throw const GuideSchemaException('troubleshooting must be a list.');
    }
    final troubleshooting = <GuideTroubleshootItem>[];
    for (final item in rawTroubleshooting) {
      if (item is! Map<String, dynamic>) {
        throw const GuideSchemaException(
          'Each troubleshooting entry must be an object.',
        );
      }
      troubleshooting.add(GuideTroubleshootItem.fromJson(item));
    }

    final domains = <String>[];
    final rawDomains = json['supportedDomains'];
    if (rawDomains != null) {
      if (rawDomains is! List<dynamic>) {
        throw const GuideSchemaException('supportedDomains must be a list.');
      }
      for (final d in rawDomains) {
        if (d is! String || d.trim().isEmpty) {
          throw const GuideSchemaException(
            'supportedDomains entries must be non-empty strings.',
          );
        }
        domains.add(d.trim().toLowerCase());
      }
    }

    GuideCleanupSection? cleanup;
    final rawCleanup = json['cleanup'];
    if (rawCleanup != null) {
      if (rawCleanup is! Map<String, dynamic>) {
        throw const GuideSchemaException('cleanup must be an object.');
      }
      cleanup = GuideCleanupSection.fromJson(rawCleanup);
    }

    final tips = List<GuideTroubleshootItem>.unmodifiable(troubleshooting);

    return ProviderGuide(
      id: id,
      displayName: displayName,
      imapPreset: imapPreset,
      steps: List<GuideStep>.unmodifiable(steps),
      troubleshooting: tips,
      lastVerified: lastVerified,
      icon: _optionalString(json, 'icon'),
      supportedDomains: List<String>.unmodifiable(domains),
      appPasswordExample: _optionalString(json, 'appPasswordExample'),
      cleanup: cleanup,
    );
  }

  /// Provider ID matching `EmailProvider.id` (e.g. `gmail_imap`).
  final String id;

  /// Human-readable provider name.
  final String displayName;

  /// Default IMAPS host/port/TLS parameters.
  final GuideImapPreset imapPreset;

  /// Ordered wizard steps ending with an `input` step.
  final List<GuideStep> steps;

  /// General troubleshooting entries for this provider.
  final List<GuideTroubleshootItem> troubleshooting;

  /// ISO-8601 date (`YYYY-MM-DD`) when links and steps were verified.
  final String lastVerified;

  /// Simple Material icon token name.
  final String? icon;

  /// Domain patterns matched in `ProviderDomainMatcher`.
  final List<String> supportedDomains;

  /// Optional non-sensitive formatting example (e.g. `abcd-efgh-ijkl-mnop`).
  final String? appPasswordExample;

  /// Optional cleanup/revocation instructions for `FinishCleanupTile`.
  final GuideCleanupSection? cleanup;
}

/// Validated catalog parsed from `provider_guides.json`.
@immutable
final class ProviderGuideCatalog {
  /// Creates a [ProviderGuideCatalog].
  const ProviderGuideCatalog({
    required this.schemaVersion,
    required this.providers,
  });

  /// Parses and validates a JSON string against the guide schema.
  factory ProviderGuideCatalog.fromJsonString(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (error) {
      throw GuideSchemaException('Invalid JSON payload: ${error.message}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const GuideSchemaException('Guide root must be a JSON object.');
    }
    return ProviderGuideCatalog.fromJson(decoded);
  }

  /// Parses and validates a decoded JSON map against the guide schema.
  factory ProviderGuideCatalog.fromJson(Map<String, dynamic> root) {
    final schemaVersion = root['schemaVersion'];
    if (schemaVersion is! int || schemaVersion != 1) {
      throw const GuideSchemaException('Unsupported or missing schemaVersion.');
    }
    final rawProviders = root['providers'];
    if (rawProviders is! List<dynamic> || rawProviders.isEmpty) {
      throw const GuideSchemaException('providers must be a non-empty list.');
    }
    final providers = <ProviderGuide>[];
    final seenIds = <String>{};
    for (final entry in rawProviders) {
      if (entry is! Map<String, dynamic>) {
        throw const GuideSchemaException('Each provider must be an object.');
      }
      final guide = ProviderGuide.fromJson(entry);
      if (!seenIds.add(guide.id)) {
        throw GuideSchemaException('Duplicate provider id "${guide.id}".');
      }
      providers.add(guide);
    }
    return ProviderGuideCatalog(
      schemaVersion: schemaVersion,
      providers: List<ProviderGuide>.unmodifiable(providers),
    );
  }

  /// Supported schema version (`1`).
  final int schemaVersion;

  /// Ordered list of supported provider guides.
  final List<ProviderGuide> providers;

  /// Looks up a provider guide by [id], or returns `null` when absent.
  ProviderGuide? byId(String id) {
    for (final guide in providers) {
      if (guide.id == id) {
        return guide;
      }
    }
    return null;
  }
}

String _requireNonEmptyString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw GuideSchemaException('Field "$key" must be a non-empty string.');
  }
  return value.trim();
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw GuideSchemaException('Field "$key" must be a string when set.');
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Uri _requireHttpsUri(Map<String, dynamic> json, String key) {
  final raw = _requireNonEmptyString(json, key);
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
    throw GuideSchemaException('Field "$key" must be a valid https:// URL.');
  }
  return uri;
}

String _requireVerifiedDate(Map<String, dynamic> json, String key) {
  final raw = _requireNonEmptyString(json, key);
  final validPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw);
  if (!validPattern || DateTime.tryParse(raw) == null) {
    throw GuideSchemaException('Field "$key" must be a YYYY-MM-DD date.');
  }
  return raw;
}
