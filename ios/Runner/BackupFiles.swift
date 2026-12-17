import Flutter
import UIKit
import Darwin

/// File access and document-picker lifetime belong here, never in the app delegate.
final class BackupFiles: NSObject, UIDocumentPickerDelegate {
  private let worker = DispatchQueue(label: "hu.elizerpist.hajnal.backup.files", qos: .userInitiated)
  private let limit: Int64 = 4294967296
  private var pending: FlutterResult?
  private var exporting = false
  private var channel: FlutterMethodChannel?

  func register(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "hu.elizerpist.hajnal/backup", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(Self.failure()); return }
      guard self.pending == nil else {
        result(FlutterError(code: "busy", message: "File operation in progress", details: nil)); return
      }
      switch call.method {
      case "privateRoot": self.run(result) { try self.root().path }
      case "availableBytes": self.run(result) { try self.capacity(self.root()) }
      case "syncPath":
        self.run(result) {
          guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else { throw FileFailure.storage }
          let url = try self.privatePath(path, backupOnly: false)
          try self.sync(url, directory: args["directory"] as? Bool ?? false)
          return nil
        }
      case "pickBackup":
        self.pending = result
        self.exporting = false
        self.present(UIDocumentPickerViewController(documentTypes: ["public.data"], in: .open))
      case "saveBackup":
        self.pending = result
        self.exporting = true
        self.worker.async {
          do {
            guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else { throw FileFailure.storage }
            let source = try self.privatePath(path, backupOnly: true)
            guard source.pathExtension == "hajnalbak" else { throw FileFailure.storage }
            let fd = open(source.path, O_RDONLY | O_NOFOLLOW)
            guard fd >= 0 else { throw Self.ioFailure() }
            defer { close(fd) }
            var info = stat()
            guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
                  info.st_size > 0, info.st_size <= self.limit else { throw FileFailure.storage }
            DispatchQueue.main.async {
              // This API also supports the application's iOS 13 deployment target.
              self.present(UIDocumentPickerViewController(url: source, in: .exportToService))
            }
          } catch { self.finish(error: error) }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func root() throws -> URL {
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    var directory = support.appendingPathComponent("hajnal_backup", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                          attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
    directory = try privatePath(directory.path, backupOnly: false)
    var info = stat()
    guard lstat(directory.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { throw Self.ioFailure() }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    guard try directory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true else { throw FileFailure.storage }
    return directory
  }

  private func privatePath(_ path: String, backupOnly: Bool) throws -> URL {
    let requested = URL(fileURLWithPath: path)
    let sandbox = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    let canonicalSandbox = sandbox.resolvingSymlinksInPath()
    let lexicalRoot = path == sandbox.path || path.hasPrefix(sandbox.path + "/") ? sandbox : canonicalSandbox
    guard path.hasPrefix("/"), !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
          path == lexicalRoot.path || path.hasPrefix(lexicalRoot.path + "/") else { throw FileFailure.storage }
    var current = requested
    while current.path != lexicalRoot.path {
      var info = stat()
      guard lstat(current.path, &info) == 0, (info.st_mode & S_IFMT) != S_IFLNK else { throw Self.ioFailure() }
      current.deleteLastPathComponent()
    }
    let canonical = requested.resolvingSymlinksInPath()
    let allowed: URL
    if backupOnly { allowed = try root() } else { allowed = canonicalSandbox }
    guard canonical.path == allowed.path || canonical.path.hasPrefix(allowed.path + "/") else { throw FileFailure.storage }
    return canonical
  }

  private func capacity(_ directory: URL) throws -> Int64 {
    let values = try directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
    if let available = values.volumeAvailableCapacityForImportantUsage { return max(0, available) }
    if let available = values.volumeAvailableCapacity { return Int64(max(0, available)) }
    throw FileFailure.storage
  }

  private func present(_ picker: UIDocumentPickerViewController) {
    guard let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
      .flatMap({ $0.windows }).first(where: { $0.isKeyWindow }),
      var controller = window.rootViewController else { finish(error: FileFailure.storage); return }
    while let presented = controller.presentedViewController { controller = presented }
    picker.delegate = self
    picker.allowsMultipleSelection = false
    controller.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(value: exporting ? false : nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let source = urls.first else { finish(error: FileFailure.storage); return }
    if exporting { finish(value: true); return }
    worker.async {
      var target: URL?
      let access = source.startAccessingSecurityScopedResource()
      defer { if access { source.stopAccessingSecurityScopedResource() } }
      do {
        let directory = try self.root()
        let id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let destination = directory.appendingPathComponent("import-\(id).hajnalbak")
        target = destination
        // Coordination downloads ubiquitous/provider-backed files before opening them.
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinated in
          do { try self.copy(coordinated, to: destination, directory: directory) }
          catch { copyError = error }
        }
        if let error = coordinationError { throw error }
        if let error = copyError { throw error }
        try self.sync(directory, directory: true)
        self.finish(value: destination.path)
      } catch {
        if let target = target { try? FileManager.default.removeItem(at: target) }
        self.finish(error: error)
      }
    }
  }

  private func copy(_ source: URL, to target: URL, directory: URL) throws {
    let input = open(source.path, O_RDONLY | O_NOFOLLOW)
    guard input >= 0 else { throw Self.ioFailure() }
    defer { close(input) }
    var info = stat()
    guard fstat(input, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
          info.st_size > 0, info.st_size <= limit else { throw FileFailure.storage }
    guard try capacity(directory) >= info.st_size else { throw FileFailure.space }
    let output = open(target.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, S_IRUSR | S_IWUSR)
    guard output >= 0 else { throw Self.ioFailure() }
    defer { close(output) }
    var buffer = [UInt8](repeating: 0, count: 65536)
    var total: Int64 = 0
    while true {
      let count = buffer.withUnsafeMutableBytes { bytes in read(input, bytes.baseAddress!, bytes.count) }
      if count < 0 { if errno == EINTR { continue }; throw Self.ioFailure() }
      if count == 0 { break }
      total += Int64(count)
      guard total <= limit else { throw FileFailure.storage }
      try buffer.withUnsafeBytes { bytes in
        var written = 0
        while written < count {
          let size = write(output, bytes.baseAddress!.advanced(by: written), count - written)
          if size < 0 { if errno == EINTR { continue }; throw Self.ioFailure() }
          guard size > 0 else { throw FileFailure.storage }
          written += size
        }
      }
    }
    guard total == info.st_size else { throw FileFailure.storage }
    guard fsync(output) == 0, fcntl(output, F_FULLFSYNC) == 0 else { throw Self.ioFailure() }
  }

  private func sync(_ url: URL, directory: Bool) throws {
    let fd = open(url.path, O_RDONLY | O_NOFOLLOW | (directory ? O_DIRECTORY : 0))
    guard fd >= 0 else { throw Self.ioFailure() }
    defer { close(fd) }
    var info = stat()
    guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == (directory ? S_IFDIR : S_IFREG),
          fsync(fd) == 0 else { throw Self.ioFailure() }
    if !directory && fcntl(fd, F_FULLFSYNC) != 0 { throw Self.ioFailure() }
    let parent = open(url.deletingLastPathComponent().path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
    guard parent >= 0 else { throw Self.ioFailure() }
    defer { close(parent) }
    guard fsync(parent) == 0 else { throw Self.ioFailure() }
  }

  private func run(_ result: @escaping FlutterResult, _ action: @escaping () throws -> Any?) {
    pending = result
    worker.async {
      do { self.finish(value: try action()) }
      catch { self.finish(error: error) }
    }
  }

  private func finish(value: Any? = nil, error: Error? = nil) {
    DispatchQueue.main.async {
      let result = self.pending
      self.pending = nil
      self.exporting = false
      if let error = error {
        let ns = error as NSError
        let space = error as? FileFailure == .space ||
          (ns.domain == NSPOSIXErrorDomain && ns.code == Int(ENOSPC)) ||
          (ns.domain == NSCocoaErrorDomain && ns.code == NSFileWriteOutOfSpaceError)
        result?(Self.failure(space: space))
      } else { result?(value) }
    }
  }

  private enum FileFailure: Error, Equatable { case storage, space }
  private static func ioFailure() -> FileFailure { errno == ENOSPC ? .space : .storage }
  private static func failure(space: Bool = false) -> FlutterError {
    FlutterError(code: space ? "space" : "storage", message: "File operation failed", details: nil)
  }
}
