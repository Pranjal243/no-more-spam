/// Public Suffix List (https://publicsuffix.org) lookups.
///
/// Pure Dart (no Flutter imports) so the guide site generator can use it.
/// The list is bundled as `assets/psl/public_suffix_list.dat` (MPL-2.0).
final class PublicSuffixList {
  PublicSuffixList._(this._rules, this._wildcards, this._exceptions);

  /// Parses the official `public_suffix_list.dat` format: one rule per line,
  /// `//` comments, `*.` wildcard rules and `!` exception rules. Both the
  /// ICANN and private sections are used, as browsers do.
  factory PublicSuffixList.parse(String data) {
    final rules = <String>{};
    final wildcards = <String>{};
    final exceptions = <String>{};
    for (final rawLine in data.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('//')) {
        continue;
      }
      // A rule ends at the first whitespace.
      final rule = line.split(RegExp(r'\s')).first.toLowerCase();
      if (rule.startsWith('!')) {
        exceptions.add(rule.substring(1));
      } else if (rule.startsWith('*.')) {
        wildcards.add(rule.substring(2));
      } else {
        rules.add(rule);
      }
    }
    if (rules.isEmpty) {
      throw const FormatException('Public suffix list has no rules.');
    }
    return PublicSuffixList._(rules, wildcards, exceptions);
  }

  final Set<String> _rules;
  final Set<String> _wildcards;
  final Set<String> _exceptions;

  /// Number of rules loaded (for sanity checks).
  int get ruleCount => _rules.length + _wildcards.length + _exceptions.length;

  /// Normalizes a host name: trims, lower-cases and drops a trailing dot.
  /// Returns `null` for values that are not plausible host names.
  static String? normalizeHost(String host) {
    var value = host.trim().toLowerCase();
    if (value.endsWith('.')) {
      value = value.substring(0, value.length - 1);
    }
    if (value.isEmpty ||
        value.length > 253 ||
        value.startsWith('.') ||
        value.contains('..') ||
        value.contains(RegExp(r'[\s/@:?#\\]'))) {
      return null;
    }
    return value;
  }

  /// The public suffix of [host] (for example `co.uk` for
  /// `mail.amazon.co.uk`), using the standard algorithm: an exception rule
  /// wins, otherwise the longest matching rule, otherwise the top-level label.
  String? publicSuffix(String host) {
    final normalized = normalizeHost(host);
    if (normalized == null) {
      return null;
    }
    final labels = normalized.split('.');
    final start = _suffixStart(labels);
    return labels.sublist(start).join('.');
  }

  /// The registrable domain ("eTLD+1") of [host]: its public suffix plus one
  /// more label (for example `amazon.co.uk` for `mail.amazon.co.uk`). Returns
  /// `null` when [host] is itself a public suffix or not a valid host.
  String? registrableDomain(String host) {
    final normalized = normalizeHost(host);
    if (normalized == null) {
      return null;
    }
    final labels = normalized.split('.');
    final start = _suffixStart(labels);
    if (start == 0) {
      return null;
    }
    return labels.sublist(start - 1).join('.');
  }

  int _suffixStart(List<String> labels) {
    // Longest candidate first, so the first hit is the longest match.
    for (var i = 0; i < labels.length; i++) {
      final candidate = labels.sublist(i).join('.');
      if (_exceptions.contains(candidate)) {
        return i + 1;
      }
      if (_rules.contains(candidate)) {
        return i;
      }
      if (i + 1 < labels.length &&
          _wildcards.contains(labels.sublist(i + 1).join('.'))) {
        return i;
      }
    }
    // Default rule "*": the last label is the public suffix.
    return labels.length - 1;
  }
}
