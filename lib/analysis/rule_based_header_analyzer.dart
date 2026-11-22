import 'package:flutter/foundation.dart';

import '../core/models/message_header.dart';
import 'header_analyzer.dart';
import 'header_parsing.dart';
import 'sender_category.dart';

/// Deterministic category classification paired with confidence metadata.
@immutable
final class SenderClassification {
  /// Creates a [SenderClassification].
  const SenderClassification({
    required this.category,
    required this.confidence,
    this.matchedSignals = const <String>[],
  });

  /// Assigned local sender category.
  final SenderCategory category;

  /// Heuristic confidence score normalized to `[0.0, 1.0]`.
  final double confidence;

  /// Non-PII rule identifiers explaining which heuristics contributed.
  final List<String> matchedSignals;
}

/// Deterministic, offline rule engine implementing [HeaderAnalyzer].
///
/// Inspects only sender domain keywords, local-part roles, normalized
/// `List-Id` identifiers, `Precedence` headers, `List-Unsubscribe` presence,
/// and in-memory `Subject` patterns (subjects are never persisted).
final class RuleBasedHeaderAnalyzer implements HeaderAnalyzer {
  /// Creates a stateless, isolate-safe [RuleBasedHeaderAnalyzer].
  const RuleBasedHeaderAnalyzer();

  @override
  SenderCategory classifySender(List<MessageHeader> headers) {
    return classifyWithConfidence(headers).category;
  }

  /// Classifies [headers] and returns both category and confidence score.
  SenderClassification classifyWithConfidence(List<MessageHeader> headers) {
    if (headers.isEmpty) {
      return const SenderClassification(
        category: SenderCategory.other,
        confidence: 0.0,
      );
    }

    final scores = <SenderCategory, double>{
      for (final category in SenderCategory.values) category: 0.0,
    };
    final signalsByCategory = <SenderCategory, Set<String>>{
      for (final category in SenderCategory.values) category: <String>{},
    };
    final generalSignals = <String>{};

    final domains = <String>{};
    final localParts = <String>{};
    final listIds = <String>{};
    var hasUnsubscribe = false;
    var bulkPrecedenceCount = 0;
    var listPrecedenceCount = 0;
    var junkPrecedenceCount = 0;

    for (final header in headers) {
      final identity = parseSenderIdentity(
        header.fromAddress,
        header.fromDisplayName,
      );
      if (identity.domain.isNotEmpty) {
        domains.add(identity.domain);
      }
      final atIndex = identity.address.indexOf('@');
      if (atIndex > 0) {
        localParts.add(identity.address.substring(0, atIndex));
      }

      final normalizedListId = normalizeListId(header.listId);
      if (normalizedListId != null) {
        listIds.add(normalizedListId);
      }

      final unsub = parseListUnsubscribe(
        header.listUnsubscribe,
        header.listUnsubscribePost,
      );
      if (unsub.hasAny) {
        hasUnsubscribe = true;
      }

      final precedence = header.precedence?.trim().toLowerCase();
      if (precedence == 'bulk') {
        bulkPrecedenceCount++;
      } else if (precedence == 'list') {
        listPrecedenceCount++;
      } else if (precedence == 'junk') {
        junkPrecedenceCount++;
      }
    }

    void addScore(SenderCategory category, double delta, String signal) {
      if (delta <= 0) {
        return;
      }
      scores[category] = (scores[category] ?? 0.0) + delta;
      signalsByCategory[category]!.add(signal);
    }

    for (final domain in domains) {
      _scoreDomain(domain, addScore);
    }
    for (final localPart in localParts) {
      _scoreLocalPart(localPart, addScore);
    }
    for (final listId in listIds) {
      _scoreListId(listId, addScore);
    }
    _scoreSubjects(headers, addScore);

    if (bulkPrecedenceCount > 0 || junkPrecedenceCount > 0) {
      final hasJunk = junkPrecedenceCount > 0;
      final tag = hasJunk ? 'precedence:junk' : 'precedence:bulk';
      generalSignals.add(tag);
      addScore(SenderCategory.promotions, 0.30, tag);
      addScore(SenderCategory.newsletters, 0.16, tag);
    }

    if (listPrecedenceCount > 0) {
      generalSignals.add('precedence:list');
      addScore(SenderCategory.forums, 0.30, 'precedence:list');
      addScore(SenderCategory.newsletters, 0.16, 'precedence:list');
    }

    if (hasUnsubscribe) {
      generalSignals.add('header:list_unsubscribe');
    }

    var bestCategory = SenderCategory.other;
    var bestScore = 0.0;
    var secondBestScore = 0.0;

    for (final category in SenderCategory.values) {
      if (category == SenderCategory.other) {
        continue;
      }
      final score = scores[category] ?? 0.0;
      if (score > bestScore) {
        secondBestScore = bestScore;
        bestScore = score;
        bestCategory = category;
      } else if (score > secondBestScore) {
        secondBestScore = score;
      }
    }

    if (bestScore < 0.25) {
      final fallbackConfidence = hasUnsubscribe ? 0.35 : 0.25;
      final fallbackSignals = generalSignals.toList()..sort();
      return SenderClassification(
        category: SenderCategory.other,
        confidence: fallbackConfidence,
        matchedSignals: List<String>.unmodifiable(fallbackSignals),
      );
    }

    final margin = (bestScore - secondBestScore).clamp(0.0, 1.0);
    final bulkBonus = hasUnsubscribe && _isBulkFriendly(bestCategory);
    final signalBonus = bulkBonus ? 0.06 : 0.0;
    final corroborationCount = signalsByCategory[bestCategory]!.length;
    final corroborationBonus = corroborationCount >= 2 ? 0.08 : 0.0;

    final rawConfidence = 0.42 +
        (bestScore.clamp(0.0, 1.5) * 0.28) +
        (margin * 0.14) +
        signalBonus +
        corroborationBonus;
    final confidence = _roundConfidence(rawConfidence.clamp(0.30, 0.98));

    final signalSet = <String>{
      ...signalsByCategory[bestCategory]!,
      ...generalSignals,
    };
    final mergedSignals = signalSet.toList()..sort();

    return SenderClassification(
      category: bestCategory,
      confidence: confidence,
      matchedSignals: List<String>.unmodifiable(mergedSignals),
    );
  }

  static bool _isBulkFriendly(SenderCategory category) {
    return category == SenderCategory.newsletters ||
        category == SenderCategory.promotions ||
        category == SenderCategory.social ||
        category == SenderCategory.jobAlerts ||
        category == SenderCategory.productUpdates ||
        category == SenderCategory.forums;
  }

  static void _scoreDomain(
    String domain,
    void Function(SenderCategory, double, String) addScore,
  ) {
    for (final rule in _domainRules) {
      if (rule.pattern.hasMatch(domain)) {
        addScore(rule.category, rule.weight, rule.signal);
      }
    }
  }

  static void _scoreLocalPart(
    String localPart,
    void Function(SenderCategory, double, String) addScore,
  ) {
    for (final rule in _localPartRules) {
      if (rule.pattern.hasMatch(localPart)) {
        addScore(rule.category, rule.weight, rule.signal);
      }
    }
  }

  static void _scoreListId(
    String listId,
    void Function(SenderCategory, double, String) addScore,
  ) {
    for (final rule in _listIdRules) {
      if (rule.pattern.hasMatch(listId)) {
        addScore(rule.category, rule.weight, rule.signal);
      }
    }
  }

  static void _scoreSubjects(
    List<MessageHeader> headers,
    void Function(SenderCategory, double, String) addScore,
  ) {
    final subjectMatchedCategories = <SenderCategory, int>{};
    var subjectCount = 0;

    for (final header in headers) {
      final rawSubject = header.subject;
      if (rawSubject == null || rawSubject.trim().isEmpty) {
        continue;
      }
      subjectCount++;
      final decoded = decodeMimeEncodedHeader(rawSubject);
      for (final rule in _subjectRules) {
        if (rule.pattern.hasMatch(decoded)) {
          subjectMatchedCategories[rule.category] =
              (subjectMatchedCategories[rule.category] ?? 0) + 1;
        }
      }
    }

    if (subjectCount == 0) {
      return;
    }

    for (final entry in subjectMatchedCategories.entries) {
      final ratio = entry.value / subjectCount;
      final weight = 0.25 + (ratio.clamp(0.0, 1.0) * 0.35);
      addScore(entry.key, weight, 'subject:${entry.key.name}');
    }
  }

  static double _roundConfidence(double value) {
    return (value * 1000).round() / 1000.0;
  }
}

@immutable
final class _KeywordRule {
  const _KeywordRule({
    required this.category,
    required this.weight,
    required this.signal,
    required this.pattern,
  });

  final SenderCategory category;
  final double weight;
  final String signal;
  final RegExp pattern;
}

const _socialDomainPattern =
    r'(?:^|\.)(linkedin|facebookmail|instagram|twitter|x|tiktok|redditmail|'
    r'pinterest|discord|snapchat|threads|bluesky)\.';

const _jobsDomainPattern =
    r'(?:^|\.)(indeed|glassdoor|ziprecruiter|monster|wellfound|greenhouse|'
    r'lever|workday|myworkdayjobs|ashbyhq|careers|jobs|recruiting)\.';

const _financeDomainPattern =
    r'(?:^|\.)(paypal|stripe|venmo|chase|bankofamerica|wellsfargo|citi|'
    r'americanexpress|amex|wise|coinbase|fidelity|schwab|vanguard|mint|'
    r'quickbooks|billing|invoice)\.';

const _travelDomainPattern =
    r'(?:^|\.)(united|delta|aa|southwest|jetblue|airbnb|booking|expedia|'
    r'kayak|hotels|marriott|hilton|uber|lyft|tripit|skyscanner|ryanair|'
    r'lufthansa)\.';

const _newsletterDomainPattern =
    r'(?:^|\.)(substack|beehiiv|ghost|buttondown|convertkit|revue|news|'
    r'newsletter|digest|editorial|morningbrew|theskimm)\.';

const _promoDomainPattern =
    r'(?:^|\.)(promo|deals|offers|shop|store|retail|marketing|sales|'
    r'outlet|clearance|boutique|coupons)\.';

const _productUpdatesDomainPattern =
    r'(?:^|\.)(github|gitlab|linear|figma|notion|vercel|atlassian|slack|'
    r'dropbox|cloudflare|heroku|sentry|changelog|updates|status)\.';

const _forumsDomainPattern =
    r'(?:^|\.)(googlegroups|groups\.io|discourse|mailman|lists|forum|'
    r'forums|community)\.';

final List<_KeywordRule> _domainRules = <_KeywordRule>[
  _KeywordRule(
    category: SenderCategory.social,
    weight: 0.72,
    signal: 'domain:social',
    pattern: RegExp(_socialDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.jobAlerts,
    weight: 0.72,
    signal: 'domain:jobs',
    pattern: RegExp(_jobsDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.finance,
    weight: 0.72,
    signal: 'domain:finance',
    pattern: RegExp(_financeDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.travel,
    weight: 0.72,
    signal: 'domain:travel',
    pattern: RegExp(_travelDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.newsletters,
    weight: 0.65,
    signal: 'domain:newsletter',
    pattern: RegExp(_newsletterDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.promotions,
    weight: 0.58,
    signal: 'domain:promo',
    pattern: RegExp(_promoDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.productUpdates,
    weight: 0.65,
    signal: 'domain:product_updates',
    pattern: RegExp(_productUpdatesDomainPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.forums,
    weight: 0.70,
    signal: 'domain:forums',
    pattern: RegExp(_forumsDomainPattern, caseSensitive: false),
  ),
];

final List<_KeywordRule> _localPartRules = <_KeywordRule>[
  _KeywordRule(
    category: SenderCategory.newsletters,
    weight: 0.42,
    signal: 'local_part:newsletter',
    pattern: RegExp(
      r'(?:newsletter|digest|briefing|editorial|weekly|daily|roundup)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.promotions,
    weight: 0.42,
    signal: 'local_part:promo',
    pattern: RegExp(
      r'(?:promo|deals|offers|marketing|sales|shop|store|rewards|vip)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.jobAlerts,
    weight: 0.45,
    signal: 'local_part:jobs',
    pattern: RegExp(
      r'(?:jobs|jobalerts|careers|recruiting|talent|hiring)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.finance,
    weight: 0.45,
    signal: 'local_part:finance',
    pattern: RegExp(
      r'(?:billing|receipts?|invoices?|statements?|payments?|accounting)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.travel,
    weight: 0.45,
    signal: 'local_part:travel',
    pattern: RegExp(
      r'(?:travel|flights?|itinerary|bookings?|reservations?)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.productUpdates,
    weight: 0.42,
    signal: 'local_part:product_updates',
    pattern: RegExp(
      r'(?:changelog|releases?|updates?|product|status)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.forums,
    weight: 0.42,
    signal: 'local_part:forums',
    pattern: RegExp(
      r'(?:forum|discuss|community|mailing-?list|groups)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.social,
    weight: 0.36,
    signal: 'local_part:social',
    pattern: RegExp(
      r'(?:social|mentions|followers|connections|friend)',
      caseSensitive: false,
    ),
  ),
];

final List<_KeywordRule> _listIdRules = <_KeywordRule>[
  _KeywordRule(
    category: SenderCategory.newsletters,
    weight: 0.45,
    signal: 'list_id:newsletter',
    pattern: RegExp(
      r'(?:newsletter|digest|briefing|weekly|daily|editorial|substack)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.promotions,
    weight: 0.45,
    signal: 'list_id:promo',
    pattern: RegExp(
      r'(?:promo|deals|offers|sale|marketing|shop|store|retail)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.jobAlerts,
    weight: 0.48,
    signal: 'list_id:jobs',
    pattern: RegExp(
      r'(?:jobs?|careers?|hiring|recruiting|opportunities)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.finance,
    weight: 0.45,
    signal: 'list_id:finance',
    pattern: RegExp(
      r'(?:billing|finance|statements?|invoices?)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.travel,
    weight: 0.45,
    signal: 'list_id:travel',
    pattern: RegExp(
      r'(?:travel|flights?|trips?|fares?|itinerary)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.productUpdates,
    weight: 0.45,
    signal: 'list_id:product_updates',
    pattern: RegExp(
      r'(?:changelog|releases?|updates?|product|roadmap)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.forums,
    weight: 0.45,
    signal: 'list_id:forums',
    pattern: RegExp(
      r'(?:forum|discuss|community|groups?|mailing-?list|dev|users)',
      caseSensitive: false,
    ),
  ),
  _KeywordRule(
    category: SenderCategory.social,
    weight: 0.45,
    signal: 'list_id:social',
    pattern: RegExp(
      r'(?:social|activity|mentions|notifications)',
      caseSensitive: false,
    ),
  ),
];

const _promoSubjectPattern =
    r'(?:\b\d+%\s*off\b|\bflash\s+sale\b|\bcoupon\b|\bpromo\s*code\b|'
    r'\bdiscount\b|\blimited\s+time\b|\bshop\s+now\b|\bclearance\b|'
    r'\bblack\s+friday\b|\bfree\s+shipping\b|\bsave\s+\$?\d+)';

const _newsletterSubjectPattern =
    r'(?:\bnewsletter\b|\bweekly\s+digest\b|\bdaily\s+digest\b|'
    r'\bmorning\s+briefing\b|\bissue\s*#?\d+\b|\bedition\s*#?\d+\b|'
    r'\broundup\b|\bthis\s+week\s+in\b)';

const _jobsSubjectPattern =
    r'(?:\bnew\s+jobs?\b|\bjob\s+alert\b|\bjobs\s+matching\b|'
    r'\bnow\s+hiring\b|\bopen\s+role\b|\bcareer\s+opportunit|'
    r'\binterview\s+invitation\b|\brecruiter\b)';

const _financeSubjectPattern =
    r'(?:\byour\s+receipt\b|\binvoice\s*#?\d*\b|\bstatement\s+ready\b|'
    r'\bpayment\s+received\b|\bpayment\s+due\b|\btransaction\s+alert\b|'
    r'\bbank\s+alert\b|\bdirect\s+deposit\b|\btax\s+document\b)';

const _travelSubjectPattern =
    r'(?:\bitinerary\b|\bboarding\s+pass\b|\bflight\s+confirmation\b|'
    r'\bcheck-?in\s+open\b|\bhotel\s+reservation\b|\bbooking\s+confirmation\b'
    r'|\bgate\s+change\b|\be-ticket\b)';

const _productUpdatesSubjectPattern =
    r'(?:\bchangelog\b|\brelease\s+notes\b|\bwhat.?s\s+new\b|'
    r'\bnew\s+feature\b|\bproduct\s+update\b|\bscheduled\s+maintenance\b|'
    r'\bapi\s+deprecation\b|\bv\d+\.\d+)';

const _socialSubjectPattern =
    r'(?:\bliked\s+your\b|\bcommented\s+on\b|\bmentioned\s+you\b|'
    r'\bstarted\s+following\b|\bnew\s+follower\b|\bconnection\s+request\b|'
    r'\bsent\s+you\s+a\s+message\b|\bfriend\s+request\b)';

const _forumsSubjectPattern =
    r'(?:^\s*(?:re:\s*)?\[[a-z0-9_.\-]+\]|\bdigest\s+for\b|\bnew\s+topic\b|'
    r'\bmailing\s+list\b|\bposted\s+in\b)';

final List<_KeywordRule> _subjectRules = <_KeywordRule>[
  _KeywordRule(
    category: SenderCategory.promotions,
    weight: 0.55,
    signal: 'subject:promotions',
    pattern: RegExp(_promoSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.newsletters,
    weight: 0.55,
    signal: 'subject:newsletters',
    pattern: RegExp(_newsletterSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.jobAlerts,
    weight: 0.55,
    signal: 'subject:jobAlerts',
    pattern: RegExp(_jobsSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.finance,
    weight: 0.55,
    signal: 'subject:finance',
    pattern: RegExp(_financeSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.travel,
    weight: 0.55,
    signal: 'subject:travel',
    pattern: RegExp(_travelSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.productUpdates,
    weight: 0.55,
    signal: 'subject:productUpdates',
    pattern: RegExp(_productUpdatesSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.social,
    weight: 0.55,
    signal: 'subject:social',
    pattern: RegExp(_socialSubjectPattern, caseSensitive: false),
  ),
  _KeywordRule(
    category: SenderCategory.forums,
    weight: 0.55,
    signal: 'subject:forums',
    pattern: RegExp(_forumsSubjectPattern, caseSensitive: false),
  ),
];
