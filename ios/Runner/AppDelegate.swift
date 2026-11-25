import Flutter
import LocalAuthentication
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalFileProtection") {
      LocalFileProtection.register(messenger: registrar.messenger())
    }
  }
}

/// Keeps the app's local data (sync checkpoints, sender aggregates, wizard
/// progress) out of iCloud and computer backups and encrypted at rest.
///
/// Uses complete-until-first-user-authentication: the strongest protection
/// class that still lets a running scan finish if the device locks. Paths are
/// never logged; errors carry no path or file content.
enum LocalFileProtection {
  static let channelName = "com.offlist.app/local_file_protection"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "protectDirectory",
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        result(try protectDirectory(atPath: path))
      } catch {
        result(
          FlutterError(
            code: "protect_failed", message: "Could not protect local data.", details: nil))
      }
    }
  }

  static func protectDirectory(atPath path: String) throws -> [String: Any] {
    let fileManager = FileManager.default
    let protection: [FileAttributeKey: Any] = [
      .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
    ]

    try fileManager.createDirectory(atPath: path, withIntermediateDirectories: true)
    try exclude(path: path, isDirectory: true, protection: protection)
    // Files created later in the directory inherit its protection class and
    // are covered by its backup exclusion; existing files are set explicitly.
    for name in try fileManager.contentsOfDirectory(atPath: path) {
      let child = (path as NSString).appendingPathComponent(name)
      var isDirectory: ObjCBool = false
      fileManager.fileExists(atPath: child, isDirectory: &isDirectory)
      try exclude(path: child, isDirectory: isDirectory.boolValue, protection: protection)
    }

    let url = URL(fileURLWithPath: path, isDirectory: true)
    let excluded = try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
    let attributes = try fileManager.attributesOfItem(atPath: path)
    let protectionClass = (attributes[.protectionKey] as? FileProtectionType)?.rawValue ?? ""
    #if targetEnvironment(simulator)
      let isSimulator = true
    #else
      let isSimulator = false
    #endif
    // Without a device passcode, data protection classes give no real
    // encryption at rest, so the app must not persist sender data.
    let passcodeSet = LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    return [
      "excludedFromBackup": excluded ?? false,
      "protectionClass": protectionClass,
      "passcodeSet": passcodeSet,
      "isSimulator": isSimulator,
    ]
  }

  private static func exclude(
    path: String, isDirectory: Bool, protection: [FileAttributeKey: Any]
  ) throws {
    var url = URL(fileURLWithPath: path, isDirectory: isDirectory)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
    try FileManager.default.setAttributes(protection, ofItemAtPath: path)
  }
}
