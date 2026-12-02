import Flutter
import UIKit
import Darwin
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pendingDate: FlutterResult?
  private weak var pickerAlert: UIAlertController?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let resetMarker = FlutterMethodChannel(name: "hu.elizerpist.hajnal/reset_marker", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    resetMarker.setMethodCallHandler { call, result in
      do {
        let directory = try Self.resetMarkerDirectory()
        let marker = directory.appendingPathComponent("application_reset_pending")
        switch call.method {
        case "exists":
          var info = stat()
          if lstat(marker.path, &info) == 0 { result(true) }
          else if errno == ENOENT { result(false) }
          else { throw Self.resetMarkerError() }
        case "create":
          let fd = open(marker.path, O_WRONLY | O_CREAT, S_IRUSR | S_IWUSR)
          guard fd >= 0 else { throw Self.resetMarkerError() }
          defer { close(fd) }
          guard fcntl(fd, F_FULLFSYNC) == 0 else { throw Self.resetMarkerError() }
          try Self.syncResetDirectory(directory.deletingLastPathComponent())
          try Self.syncResetDirectory(directory)
          result(nil)
        case "clear":
          if unlink(marker.path) != 0 && errno != ENOENT { throw Self.resetMarkerError() }
          try Self.syncResetDirectory(directory)
          result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      } catch {
        result(FlutterError(code: "reset_marker", message: error.localizedDescription, details: nil))
      }
    }
    let diagnostics = FlutterMethodChannel(name: "hu.elizerpist.hajnal/voice_diagnostics", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    diagnostics.setMethodCallHandler { call, result in
      if call.method == "hasSamples" {
        guard let args = call.arguments as? [String: String], let path = args["path"],
              let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { result(false); return }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard url.path.hasPrefix(root.resolvingSymlinksInPath().path + "/") else { result(false); return }
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .audio).first,
              let reader = try? AVAssetReader(asset: asset) else { result(false); return }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        guard reader.canAdd(output) else { result(false); return }
        reader.add(output)
        guard reader.startReading(), let sample = output.copyNextSampleBuffer() else { result(false); return }
        result(CMSampleBufferGetTotalSampleSize(sample) > 0)
        reader.cancelReading()
        return
      }
      guard call.method == "metadata" else { result(FlutterMethodNotImplemented); return }
      var system = utsname()
      uname(&system)
      let modelCapacity = MemoryLayout.size(ofValue: system.machine)
      let model = withUnsafePointer(to: &system.machine) {
        $0.withMemoryRebound(to: CChar.self, capacity: modelCapacity) { String(cString: $0) }
      }
      let bundle = Bundle.main
      let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
      let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
      result(["platform": "iOS", "model": model, "os": "iOS \(UIDevice.current.systemVersion)", "version": "\(version)+\(build)"])
    }
    let guardChannel = FlutterMethodChannel(name: "hu.elizerpist.hajnal/lock_guard", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    guardChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "time":
        let uptime = ProcessInfo.processInfo.systemUptime
        let boot = Int((Date().timeIntervalSince1970 - uptime) / 60)
        result(["uptime": Int(uptime), "boot": String(boot)])
      case "reveal":
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
          for window in scene.windows { window.viewWithTag(880032)?.removeFromSuperview() }
        }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    let voiceBackup = FlutterMethodChannel(name: "hu.elizerpist.hajnal/voice_backup", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    voiceBackup.setMethodCallHandler { call, result in
      guard call.method == "excludeStaging" else { result(FlutterMethodNotImplemented); return }
      do {
        let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        var staging = root.appendingPathComponent("voice_staging", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try staging.setResourceValues(values)
        result(nil)
      } catch {
        result(FlutterError(code: "voice_backup", message: "Could not protect staging directory", details: nil))
      }
    }
    let channel = FlutterMethodChannel(name: "hu.elizerpist.hajnal/date_picker", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pick" else { result(FlutterMethodNotImplemented); return }
      guard let self = self, self.pendingDate == nil else { result(FlutterError(code: "busy", message: "Date picker is already open", details: nil)); return }
      guard let args = call.arguments as? [String: Int],
            let year = args["year"], let month = args["month"], let day = args["day"],
            let maxYear = args["maxYear"], let maxMonth = args["maxMonth"], let maxDay = args["maxDay"],
            let initial = Calendar.current.date(from: DateComponents(year: year, month: month, day: day)),
            let maximum = Calendar.current.date(from: DateComponents(year: maxYear, month: maxMonth, day: maxDay)),
            let window = UIApplication.shared.connectedScenes
              .compactMap({ $0 as? UIWindowScene })
              .flatMap({ $0.windows })
              .first(where: { $0.isKeyWindow }),
            let root = window.rootViewController else {
        result(FlutterError(code: "arguments", message: "Invalid date or unavailable window", details: nil)); return
      }
      self.pendingDate = result
      let datePicker = UIDatePicker()
      datePicker.datePickerMode = .date
      if #available(iOS 13.4, *) { datePicker.preferredDatePickerStyle = .wheels }
      datePicker.maximumDate = maximum
      datePicker.date = min(initial, maximum)
      let alert = UIAlertController(title: "Kezdődátum", message: "\n\n\n\n\n\n\n\n\n", preferredStyle: .alert)
      datePicker.translatesAutoresizingMaskIntoConstraints = false
      alert.view.addSubview(datePicker)
      NSLayoutConstraint.activate([
        datePicker.centerXAnchor.constraint(equalTo: alert.view.centerXAnchor),
        datePicker.topAnchor.constraint(equalTo: alert.view.topAnchor, constant: 42),
        datePicker.widthAnchor.constraint(equalTo: alert.view.widthAnchor, constant: -16),
        datePicker.heightAnchor.constraint(equalToConstant: 180)
      ])
      alert.addAction(UIAlertAction(title: "Mégse", style: .cancel) { _ in self.finishDate(nil) })
      alert.addAction(UIAlertAction(title: "Kész", style: .default) { _ in
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: datePicker.date)
        self.finishDate(["year": parts.year!, "month": parts.month!, "day": parts.day!])
      })
      self.pickerAlert = alert
      root.present(alert, animated: true)
    }
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    pickerAlert?.dismiss(animated: false)
    finishDate(nil)
    super.applicationDidEnterBackground(application)
  }

  private func finishDate(_ value: [String: Int]?) {
    let result = pendingDate
    pendingDate = nil
    pickerAlert = nil
    result?(value)
  }

  private static func resetMarkerDirectory() throws -> URL {
    let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    var directory = root.appendingPathComponent("reset_state", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    return directory
  }

  private static func syncResetDirectory(_ directory: URL) throws {
    let fd = open(directory.path, O_RDONLY)
    guard fd >= 0 else { throw resetMarkerError() }
    defer { close(fd) }
    guard fsync(fd) == 0 else { throw resetMarkerError() }
  }

  private static func resetMarkerError() -> NSError {
    NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
  }
}
