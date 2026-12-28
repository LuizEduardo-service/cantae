import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    excludeDocumentsFromBackup()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Keeps the database, library and profile photo out of the iCloud backup
  /// (PRD §11.2, QR-02). Some file operations reset the flag, and erasing all
  /// data recreates the database, so it is reapplied at every launch.
  private func excludeDocumentsFromBackup() {
    let manager = FileManager.default
    guard let documents = manager.urls(for: .documentDirectory, in: .userDomainMask).first
    else { return }
    let items = (try? manager.contentsOfDirectory(
      at: documents, includingPropertiesForKeys: nil)) ?? []
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    for var url in [documents] + items {
      try? url.setResourceValues(values)
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // "Abrir ajustes" on the room screens (ROOM-20, ROOM-57).
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CantaeSystemSettings") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "cantae/system_settings",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "openAppSettings",
        let url = URL(string: UIApplication.openSettingsURLString)
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      UIApplication.shared.open(url)
      result(nil)
    }
    // Free space before a Studio extraction (STU-38).
    guard let storage = engineBridge.pluginRegistry.registrar(forPlugin: "CantaeStorage") else {
      return
    }
    FlutterMethodChannel(name: "cantae/storage", binaryMessenger: storage.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "freeBytes" else {
          result(FlutterMethodNotImplemented)
          return
        }
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let values = try? documents.resourceValues(
          forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let bytes = values?.volumeAvailableCapacityForImportantUsage {
          result(NSNumber(value: bytes))
        } else {
          result(FlutterError(code: "unavailable", message: nil, details: nil))
        }
      }
  }
}
