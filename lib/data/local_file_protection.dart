import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Protects the directory holding the app's local data (sync checkpoints,
/// sender aggregates, wizard progress) and reports whether sender data may
/// be written there.
abstract interface class LocalFileProtection {
  /// Excludes [directory] and its files from backups, applies the strongest
  /// data-protection class that still lets scans run, and reports the result.
  /// Never throws: failures are reported as an unprotected status.
  Future<LocalFileProtectionStatus> protect(Directory directory);
}

/// Result of protecting the local data directory.
@immutable
final class LocalFileProtectionStatus {
  /// Creates a [LocalFileProtectionStatus].
  const LocalFileProtectionStatus({
    required this.excludedFromBackup,
    required this.protectionClass,
    required this.passcodeSet,
    this.isSimulator = false,
    this.simulatorOverride = false,
  });

  /// Status on platforms protected by other means (Android: the manifest
  /// disables cloud backup and device transfer; files live in app-private
  /// storage encrypted by the OS).
  static const LocalFileProtectionStatus notApplicable =
      LocalFileProtectionStatus(
    excludedFromBackup: true,
    protectionClass: PlatformLocalFileProtection.requiredProtectionClass,
    passcodeSet: true,
  );

  /// Status when the platform call failed.
  static const LocalFileProtectionStatus failed = LocalFileProtectionStatus(
    excludedFromBackup: false,
    protectionClass: '',
    passcodeSet: false,
  );

  /// Whether the directory carries `NSURLIsExcludedFromBackupKey`.
  final bool excludedFromBackup;

  /// The directory's iOS file protection class as reported by iOS.
  final String protectionClass;

  /// Whether the device has a passcode. Without one, data protection
  /// classes give no real encryption at rest.
  final bool passcodeSet;

  /// Running on the iOS simulator (no passcode, no data protection).
  final bool isSimulator;

  /// Debug-only simulator override (see
  /// [PlatformLocalFileProtection.simulatorOverrideFlag]).
  final bool simulatorOverride;

  /// Whether sender data may be written to disk.
  bool get isProtected {
    if (isSimulator && simulatorOverride) {
      return excludedFromBackup;
    }
    return excludedFromBackup &&
        passcodeSet &&
        protectionClass == PlatformLocalFileProtection.requiredProtectionClass;
  }
}

/// iOS implementation over a method channel (handled in `AppDelegate.swift`):
/// sets `NSURLIsExcludedFromBackupKey` and
/// `NSFileProtectionCompleteUntilFirstUserAuthentication` on the directory
/// and its files, then reads both back together with whether a device
/// passcode is set.
///
/// Complete-until-first-authentication is the strongest class that still
/// lets a scan finish if the device locks mid-scan.
final class PlatformLocalFileProtection implements LocalFileProtection {
  /// Creates a [PlatformLocalFileProtection].
  const PlatformLocalFileProtection({
    MethodChannel channel = defaultChannel,
    bool? isIOS,
    bool? allowSimulatorOverride,
  })  : _channel = channel,
        _isIOS = isIOS,
        _allowSimulatorOverride = allowSimulatorOverride;

  /// Channel name shared with `ios/Runner/AppDelegate.swift`.
  static const MethodChannel defaultChannel =
      MethodChannel('com.offlist.app/local_file_protection');

  /// `FileProtectionType.completeUntilFirstUserAuthentication.rawValue`.
  static const String requiredProtectionClass =
      'NSFileProtectionCompleteUntilFirstUserAuthentication';

  /// `--dart-define=OFFLIST_SIMULATOR_STORAGE_OVERRIDE=true` lets a debug
  /// build on the iOS simulator (which has no passcode or data protection)
  /// save results to disk. Ignored in release/profile builds and on devices.
  static const bool simulatorOverrideFlag =
      bool.fromEnvironment('OFFLIST_SIMULATOR_STORAGE_OVERRIDE');

  final MethodChannel _channel;
  final bool? _isIOS;
  final bool? _allowSimulatorOverride;

  bool get _onIOS =>
      _isIOS ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  bool get _overrideAllowed =>
      _allowSimulatorOverride ?? (kDebugMode && simulatorOverrideFlag);

  @override
  Future<LocalFileProtectionStatus> protect(Directory directory) async {
    if (!_onIOS) {
      return LocalFileProtectionStatus.notApplicable;
    }
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>(
        'protectDirectory',
        <String, Object?>{'path': directory.path},
      );
      final isSimulator = reply?['isSimulator'] == true;
      return LocalFileProtectionStatus(
        excludedFromBackup: reply?['excludedFromBackup'] == true,
        protectionClass: reply?['protectionClass'] as String? ?? '',
        passcodeSet: reply?['passcodeSet'] == true,
        isSimulator: isSimulator,
        simulatorOverride: isSimulator && _overrideAllowed,
      );
    } on Object {
      return LocalFileProtectionStatus.failed;
    }
  }
}
