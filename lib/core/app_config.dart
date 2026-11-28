/// App-wide constants. The app name lives here only: user-facing text gets it
/// through localisation placeholders, never as a hard-coded string.
abstract final class AppConfig {
  /// Visible app name.
  static const String appName = 'Off My List';

  /// Version name, equal to the part of `version:` in pubspec.yaml before
  /// the `+` (checked by a test).
  static const String versionName = '0.1.0';

  /// Build number, equal to the part of `version:` in pubspec.yaml after
  /// the `+` (checked by a test).
  static const String buildNumber = '1';
}
