import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Protects the directory holding the app's local data (sync checkpoints,
/// sender aggregates, wizard progress).
abstract interface class LocalFileProtection {
  /// Excludes [directory] and its files from backups and applies the
  /// strongest data-protection class that still lets scans run.
  Future<void> protect(Directory directory);
}

/// Result reported by the platform after protecting a directory.
@immutable
final class LocalFileProtectionStatus {
  /// Creates a [LocalFileProtectionStatus].
  const LocalFileProtectionStatus({
    required this.excludedFromBackup,
    required this.protectionClass,
    this.isSimulator = false,
  });

  /// Whether the directory carries `NSURLIsExcludedFromBackupKey`.
  final bool excludedFromBackup;

  /// The directory's iOS file protection class as reported by iOS.
  final String protectionClass;

  /// The iOS simulator has no data protection, so it reports no class.
  final bool isSimulator;

  /// Whether the status matches the app's requirement. On a device both
  /// values must hold; on the simulator only backup exclusion can.
  bool get isProtected =>
      excludedFromBackup &&
      (isSimulator ||
          protectionClass ==
              PlatformLocalFileProtection.requiredProtectionClass);
}

/// iOS implementation over a method channel (handled in `AppDelegate.swift`):
/// sets `NSURLIsExcludedFromBackupKey` and
/// `NSFileProtectionCompleteUntilFirstUserAuthentication` on the directory
/// and the files in it, then reads both values back.
///
/// Complete-until-first-authentication is the strongest class that still
/// lets a scan finish if the device locks mid-scan. On Android the manifest
/// disables cloud backup and device transfer, so this is a no-op there.
final class PlatformLocalFileProtection implements LocalFileProtection {
  /// Creates a [PlatformLocalFileProtection].
  const PlatformLocalFileProtection({
    MethodChannel channel = defaultChannel,
    bool? isIOS,
  })  : _channel = channel,
        _isIOS = isIOS;

  /// Channel name shared with `ios/Runner/AppDelegate.swift`.
  static const MethodChannel defaultChannel =
      MethodChannel('com.offlist.app/local_file_protection');

  /// `FileProtectionType.completeUntilFirstUserAuthentication.rawValue`.
  static const String requiredProtectionClass =
      'NSFileProtectionCompleteUntilFirstUserAuthentication';

  final MethodChannel _channel;
  final bool? _isIOS;

  bool get _onIOS =>
      _isIOS ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> protect(Directory directory) async {
    if (!_onIOS) {
      return;
    }
    final reply = await _channel.invokeMapMethod<String, Object?>(
      'protectDirectory',
      <String, Object?>{'path': directory.path},
    );
    final status = LocalFileProtectionStatus(
      excludedFromBackup: reply?['excludedFromBackup'] == true,
      protectionClass: reply?['protectionClass'] as String? ?? '',
      isSimulator: reply?['isSimulator'] == true,
    );
    if (!status.isProtected) {
      // Startup check: refuse to continue silently with unprotected data.
      throw StateError('Local data directory could not be protected.');
    }
  }
}
