import Flutter
import UIKit
import Darwin
import AVFoundation
import Contacts
import ContactsUI

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let imeCompletions = HajnalImeCompletionStream()
  private let backupFiles = BackupFiles()
  private var pendingDate: FlutterResult?
  private weak var pickerAlert: UIAlertController?
  private var pendingTime: FlutterResult?
  private weak var timePickerAlert: UIAlertController?
  private var pendingContact: FlutterResult?
  private weak var contactPicker: CNContactPickerViewController?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    backupFiles.register(engineBridge.applicationRegistrar.messenger())
    let imeChannel = FlutterEventChannel(name: "hu.elizerpist.hajnal/ime_insets", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    imeChannel.setStreamHandler(imeCompletions)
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
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes where scene.activationState == .foregroundActive {
          for window in scene.windows { window.viewWithTag(880032)?.removeFromSuperview() }
        }
        result(nil)
      case "privacyColors":
        guard let args = call.arguments as? [String: NSNumber],
              let background = args["background"], let accent = args["accent"] else {
          result(FlutterError(code: "arguments", message: "Missing privacy colors", details: nil)); return
        }
        SceneDelegate.setPrivacyColors(background: background.uint32Value, accent: accent.uint32Value)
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
    let contacts = FlutterMethodChannel(name: "hu.elizerpist.hajnal/contact_picker", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    contacts.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pick" else { result(FlutterMethodNotImplemented); return }
      guard let self = self else { result(FlutterError(code: "unavailable", message: "Contact picker is unavailable", details: nil)); return }
      guard self.pendingContact == nil else { result(FlutterError(code: "busy", message: "Contact picker is already open", details: nil)); return }
      guard let window = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .flatMap({ $0.windows })
        .first(where: { $0.isKeyWindow }),
        var root = window.rootViewController else {
        result(FlutterError(code: "unavailable", message: "Contact picker is unavailable", details: nil)); return
      }
      while let presented = root.presentedViewController { root = presented }
      let picker = CNContactPickerViewController()
      picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
      picker.delegate = self
      self.pendingContact = result
      self.contactPicker = picker
      root.present(picker, animated: true)
    }
    let timeChannel = FlutterMethodChannel(name: "hu.elizerpist.hajnal/time_picker", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    timeChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pick" else { result(FlutterMethodNotImplemented); return }
      guard let self = self else { result(FlutterError(code: "unavailable", message: "Az időválasztó nem érhető el", details: nil)); return }
      guard self.pendingTime == nil else { result(FlutterError(code: "busy", message: "Időválasztás folyamatban", details: nil)); return }
      guard let args = call.arguments as? [String: Int], let hour = args["hour"], let minute = args["minute"],
            (0...23).contains(hour), (0...59).contains(minute),
            let window = UIApplication.shared.connectedScenes
              .compactMap({ $0 as? UIWindowScene })
              .flatMap({ $0.windows })
              .first(where: { $0.isKeyWindow }),
            let root = window.rootViewController else {
        result(FlutterError(code: "arguments", message: "Érvénytelen időpont vagy nem elérhető ablak", details: nil)); return
      }
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(secondsFromGMT: 0)!
      guard let initial = calendar.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: hour, minute: minute)) else {
        result(FlutterError(code: "arguments", message: "Érvénytelen időpont", details: nil)); return
      }
      self.pendingTime = result
      let picker = UIDatePicker()
      picker.datePickerMode = .time
      picker.timeZone = calendar.timeZone
      if #available(iOS 13.4, *) { picker.preferredDatePickerStyle = .wheels }
      picker.date = initial
      let alert = UIAlertController(title: "Időpont", message: "\n\n\n\n\n\n\n\n\n", preferredStyle: .alert)
      picker.translatesAutoresizingMaskIntoConstraints = false
      alert.view.addSubview(picker)
      NSLayoutConstraint.activate([
        picker.centerXAnchor.constraint(equalTo: alert.view.centerXAnchor),
        picker.topAnchor.constraint(equalTo: alert.view.topAnchor, constant: 42),
        picker.widthAnchor.constraint(equalTo: alert.view.widthAnchor, constant: -16),
        picker.heightAnchor.constraint(equalToConstant: 180)
      ])
      alert.addAction(UIAlertAction(title: "Mégse", style: .cancel) { _ in self.finishTime(nil) })
      alert.addAction(UIAlertAction(title: "Kész", style: .default) { _ in
        let parts = calendar.dateComponents([.hour, .minute], from: picker.date)
        guard let h = parts.hour, let m = parts.minute else {
          self.finishTime(FlutterError(code: "invalid_time", message: "Érvénytelen időpont", details: nil)); return
        }
        self.finishTime(["hour": h, "minute": m])
      })
      self.timePickerAlert = alert
      root.present(alert, animated: true)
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
    timePickerAlert?.dismiss(animated: false)
    finishTime(nil)
    contactPicker?.dismiss(animated: false)
    finishContact(nil)
    super.applicationDidEnterBackground(application)
  }

  private func finishContact(_ value: Any?) {
    let result = pendingContact
    pendingContact = nil
    contactPicker = nil
    result?(value)
  }

  private func finishTime(_ value: Any?) {
    let result = pendingTime
    pendingTime = nil
    timePickerAlert = nil
    result?(value)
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

// The picker grants access only to the phone property chosen by the user.
extension AppDelegate: CNContactPickerDelegate {
  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    guard picker === contactPicker else { return }
    finishContact(nil)
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
    guard picker === contactPicker else { return }
    guard let phone = contactProperty.value as? CNPhoneNumber,
          !phone.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      finishContact(FlutterError(code: "invalid_contact", message: "Selected phone is unavailable", details: nil))
      return
    }
    let name = CNContactFormatter.string(from: contactProperty.contact, style: .fullName) ?? ""
    finishContact(["name": name, "phone": phone.stringValue])
  }
}

// UIKit supplies target bounds/completion; Flutter supplies each painted inset.
private func imeKeyWindow() -> UIWindow? {
  return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    .flatMap { $0.windows }.first { $0.isKeyWindow }
}

private final class HajnalImeCompletionStream: NSObject, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var observers: [NSObjectProtocol] = []
  private var subscriptionGeneration = 0
  private var motionGeneration = 0

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    sink = events
    let generation = subscriptionGeneration
    // A newer keyboard transition invalidates an already queued completion.
    for name in [UIResponder.keyboardWillShowNotification,
                 UIResponder.keyboardWillChangeFrameNotification,
                 UIResponder.keyboardWillHideNotification] {
      let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
        guard (notification.userInfo?[UIResponder.keyboardIsLocalUserInfoKey] as? NSNumber)?.boolValue != false else { return }
        guard let self = self else { return }
        self.motionGeneration += 1
        guard let frame = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue,
              let window = imeKeyWindow() else { return }
        let local = window.convert(frame, from: nil)
        let overlap = local.maxY >= window.bounds.maxY ? min(window.bounds.height, max(0, window.bounds.maxY - local.minY)) : 0
        self.sink?(["stage": "metrics", "generation": self.motionGeneration,
                    "target": overlap * window.screen.scale])
      }
      observers.append(observer)
    }
    for name in [UIResponder.keyboardDidShowNotification,
                 UIResponder.keyboardDidChangeFrameNotification,
                 UIResponder.keyboardDidHideNotification] {
      let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
        guard (notification.userInfo?[UIResponder.keyboardIsLocalUserInfoKey] as? NSNumber)?.boolValue != false else { return }
        guard let self = self else { return }
        let motion = self.motionGeneration
        // Finish the current UIKit notification dispatch before publishing its endpoint.
        DispatchQueue.main.async { [weak self] in
          guard let self = self, self.subscriptionGeneration == generation,
                self.motionGeneration == motion else { return }
          self.sink?(nil)
        }
      }
      observers.append(observer)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  private func stop() {
    subscriptionGeneration += 1
    sink = nil
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    observers.removeAll()
  }

  deinit { stop() }
}
