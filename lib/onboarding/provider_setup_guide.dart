import 'package:flutter/foundation.dart';

/// Guided one-time onboarding metadata for connecting a provider safely.
@immutable
final class ProviderSetupGuide {
  /// Creates a [ProviderSetupGuide] for [providerId].
  const ProviderSetupGuide({
    required this.providerId,
    required this.steps,
  });

  /// Matching `EmailProvider.id`.
  final String providerId;

  /// Ordered, human-readable setup instructions (e.g., app-password creation).
  final List<String> steps;
}
