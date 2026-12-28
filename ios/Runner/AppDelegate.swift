import Flutter
import UIKit
import workmanager

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      FlutterMethodChannel(name: "fuelapp/integrity", binaryMessenger: controller.binaryMessenger)
        .setMethodCallHandler { call, result in
          if call.method == "rootReason" { result(AppDelegate.jailbreakReason()) } else { result(FlutterMethodNotImplemented) }
        }
    }
    // Periodic background sync (BGTaskScheduler); the identifier is listed in Info.plist.
    WorkmanagerPlugin.registerPeriodicTask(withIdentifier: "fm.periodic-sync", frequency: NSNumber(value: 30 * 60))
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Why this phone looks jailbroken, or nil. Always nil on the simulator.
  static func jailbreakReason() -> String? {
    #if targetEnvironment(simulator)
    return nil
    #else
    let paths = [
      "/Applications/Cydia.app", "/Library/MobileSubstrate/MobileSubstrate.dylib",
      "/bin/bash", "/usr/sbin/sshd", "/etc/apt", "/private/var/lib/apt/",
      "/var/jb", "/usr/bin/ssh",
    ]
    if let hit = paths.first(where: { FileManager.default.fileExists(atPath: $0) }) {
      return "jailbreak file: \(hit)"
    }
    let probe = "/private/jb_probe.txt"
    do {
      try "x".write(toFile: probe, atomically: true, encoding: .utf8)
      try? FileManager.default.removeItem(atPath: probe)
      return "sandbox escape (wrote outside app container)"
    } catch {
      return nil
    }
    #endif
  }
}
