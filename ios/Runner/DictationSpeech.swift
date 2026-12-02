import AVFoundation
import Flutter
import Foundation
import Speech

final class DictationSpeech {
  private let channel: FlutterMethodChannel
  private var recognizer: SFSpeechRecognizer?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var engine: AVAudioEngine?
  private var attempt: Int?
  private var startResult: FlutterResult?
  private var tapInstalled = false
  private var observer: NSObjectProtocol?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "hu.elizerpist.hajnal/dictation_speech", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "availability": result(self.available() ? "available" : "unavailable")
      case "start":
        guard let args = call.arguments as? [String: Int], let id = args["attempt"] else {
          result(FlutterError(code: "arguments", message: "Invalid attempt", details: nil)); return
        }
        self.start(id, result)
      case "finish":
        guard let args = call.arguments as? [String: Int], self.attempt == args["attempt"] else {
          result(FlutterError(code: "inactive", message: "Recognition is not active", details: nil)); return
        }
        self.stopAudio()
        self.request?.endAudio()
        let id = self.attempt
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
          guard let self = self, self.attempt == id, let id = id else { return }
          self.emit(id, "error")
          self.close()
        }
        result(nil)
      case "cancel":
        if let args = call.arguments as? [String: Int], self.attempt == args["attempt"] { self.close() }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    observer = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
    ) { [weak self] notification in
      guard let self = self, let id = self.attempt,
            let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
            raw == AVAudioSession.InterruptionType.began.rawValue else { return }
      self.emit(id, "interrupted")
      self.close()
    }
  }

  private func available() -> Bool {
    let supported = SFSpeechRecognizer.supportedLocales().contains {
      $0.identifier.replacingOccurrences(of: "_", with: "-").lowercased() == "hu-hu"
    }
    guard supported, let speech = SFSpeechRecognizer(locale: Locale(identifier: "hu-HU")) else { return false }
    return speech.isAvailable && speech.supportsOnDeviceRecognition
  }

  private func start(_ id: Int, _ result: @escaping FlutterResult) {
    guard attempt == nil else { result(FlutterError(code: "busy", message: "Recognizer is busy", details: nil)); return }
    guard available() else { result(FlutterError(code: "unavailable", message: "On-device recognizer unavailable", details: nil)); return }
    attempt = id
    startResult = result
    SFSpeechRecognizer.requestAuthorization { [weak self] status in
      DispatchQueue.main.async {
        guard let self = self, self.attempt == id else { return }
        guard status == .authorized else {
          self.failStart("permission")
          return
        }
        self.startAudio(id)
      }
    }
  }

  private func startAudio(_ id: Int) {
    guard let speech = SFSpeechRecognizer(locale: Locale(identifier: "hu-HU")),
          speech.supportsOnDeviceRecognition else { failStart("unavailable"); return }
    do {
      try AVAudioSession.sharedInstance().setActive(true)
      let audio = AVAudioEngine()
      let recognition = SFSpeechAudioBufferRecognitionRequest()
      recognition.requiresOnDeviceRecognition = true
      recognition.shouldReportPartialResults = false
      recognizer = speech
      request = recognition
      engine = audio
      let format = audio.inputNode.outputFormat(forBus: 0)
      audio.inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
        recognition.append(buffer)
      }
      tapInstalled = true
      task = speech.recognitionTask(with: recognition) { [weak self] recognitionResult, error in
        DispatchQueue.main.async {
          guard let self = self, self.attempt == id else { return }
          if let recognitionResult = recognitionResult, recognitionResult.isFinal {
            self.channel.invokeMethod("event", arguments: ["attempt": id, "type": "result", "text": recognitionResult.bestTranscription.formattedString])
            self.close()
          } else if error != nil {
            self.emit(id, "error")
            self.close()
          }
        }
      }
      audio.prepare()
      try audio.start()
      guard audio.isRunning else { throw NSError(domain: "dictation.audio", code: 1) }
      startResult?(nil)
      startResult = nil
    } catch { failStart("microphone") }
  }

  private func emit(_ id: Int, _ type: String) {
    channel.invokeMethod("event", arguments: ["attempt": id, "type": type])
  }

  private func failStart(_ code: String) {
    startResult?(FlutterError(code: code, message: "On-device recognition failed", details: nil))
    startResult = nil
    close()
  }

  private func stopAudio() {
    if tapInstalled { engine?.inputNode.removeTap(onBus: 0); tapInstalled = false }
    engine?.stop()
    engine = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  func close() {
    startResult?(FlutterError(code: "cancelled", message: "Recognition cancelled", details: nil))
    startResult = nil
    attempt = nil
    stopAudio()
    request?.endAudio()
    task?.cancel()
    task = nil
    request = nil
    recognizer = nil
  }

  deinit {
    if let observer = observer { NotificationCenter.default.removeObserver(observer) }
    close()
  }
}
