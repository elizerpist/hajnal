import CryptoKit
import Flutter
import Foundation

final class DictationModels {
  private let channel: FlutterMethodChannel
  private let worker = DispatchQueue(label: "hu.elizerpist.hajnal.dictation.models", qos: .userInitiated)
  private let engines = Set(["whisper_base", "whisper_small", "parakeet_v3"])
  private let lock = NSLock()
  private var pending = Set<Int>()
  private var cancelled = Set<Int>()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "hu.elizerpist.hajnal/dictation_models", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      if call.method == "cancel" {
        if let arguments = call.arguments as? [String: Any], let id = arguments["attempt"] as? Int {
          self.lock.lock()
          if self.pending.contains(id) { self.cancelled.insert(id) }
          self.lock.unlock()
        }
        result(nil)
        return
      }
      guard call.method == "available" || call.method == "prepare" else { result(FlutterMethodNotImplemented); return }
      guard let arguments = call.arguments as? [String: Any], let engine = arguments["engine"] as? String,
            self.engines.contains(engine) else {
        result(FlutterError(code: "engine", message: "Invalid model identifier", details: nil)); return
      }
      let id = arguments["attempt"] as? Int
      if call.method == "prepare" && id == nil {
        result(FlutterError(code: "arguments", message: "Invalid attempt", details: nil)); return
      }
      if let id = id, call.method == "prepare" {
        self.lock.lock()
        self.pending.insert(id)
        self.lock.unlock()
      }
      self.worker.async {
        defer {
          if let id = id {
            self.lock.lock()
            self.pending.remove(id)
            self.cancelled.remove(id)
            self.lock.unlock()
          }
        }
        do {
          let items = try self.entries(engine)
          var paths: [String: String] = [:]
          for item in items {
            let file = try self.file(engine, item)
            if call.method == "prepare" { try self.verify(file, item, id!) }
            paths[item["name"] as! String] = file.path
          }
          let value: Any = call.method == "available" ? true as Any : paths as Any
          DispatchQueue.main.async { result(value) }
        } catch {
          DispatchQueue.main.async { result(FlutterError(code: "model", message: "Model unavailable or invalid", details: nil)) }
        }
      }
    }
  }

  private func invalid() -> NSError { NSError(domain: "dictation.model", code: 1) }

  private func entries(_ engine: String) throws -> [[String: Any]] {
    guard let root = Bundle.main.resourceURL else { throw invalid() }
    let data = try Data(contentsOf: root.appendingPathComponent("dictation/manifest.json"))
    guard let manifest = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          manifest["version"] as? Int == 1,
          let all = manifest["files"] as? [[String: Any]] else { throw invalid() }
    let items = all.filter { $0["engine"] as? String == engine }
    guard items.count == (engine == "parakeet_v3" ? 4 : 1) else { throw invalid() }
    return items
  }

  private func file(_ engine: String, _ item: [String: Any]) throws -> URL {
    guard let name = item["name"] as? String,
          name != ".", name != "..",
          name.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil,
          let expected = item["size"] as? Int,
          let root = Bundle.main.resourceURL else { throw invalid() }
    let url = root.appendingPathComponent("dictation/\(engine)/\(name)")
    let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
    guard (attributes[.size] as? NSNumber)?.intValue == expected else { throw invalid() }
    return url
  }

  private func verify(_ file: URL, _ item: [String: Any], _ id: Int) throws {
    guard let expected = item["sha256"] as? String,
          let stream = InputStream(url: file) else { throw invalid() }
    stream.open()
    defer { stream.close() }
    var hash = SHA256()
    var buffer = [UInt8](repeating: 0, count: 1024 * 1024)
    while true {
      lock.lock()
      let isCancelled = cancelled.contains(id)
      lock.unlock()
      if isCancelled { throw invalid() }
      let count = stream.read(&buffer, maxLength: buffer.count)
      if count < 0 { throw invalid() }
      if count == 0 { break }
      hash.update(data: Data(buffer[0..<count]))
    }
    lock.lock()
    let isCancelled = cancelled.contains(id)
    lock.unlock()
    if isCancelled { throw invalid() }
    guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == expected else { throw invalid() }
  }
}
