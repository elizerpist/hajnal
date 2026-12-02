import AVFoundation
import Foundation

class RecorderFileDelegate: NSObject, AudioRecordingFileDelegate, AVAudioRecorderDelegate {
  var config: RecordConfig?

  private var m_audioRecorder: AVAudioRecorder?
  private var m_path: String?
  private var m_onRecord: () -> ()
  private var m_onPause: () -> ()
  private var m_onStop: () -> ()
  private var m_onUnexpectedStop: (Bool) -> ()
  private let m_manageAudioSession: Bool

  init(manageAudioSession: Bool, onRecord: @escaping () -> (), onPause: @escaping () -> (), onStop: @escaping () -> (), onUnexpectedStop: @escaping (Bool) -> ()) {
    m_manageAudioSession = manageAudioSession
    m_onRecord = onRecord
    m_onPause = onPause
    m_onStop = onStop
    m_onUnexpectedStop = onUnexpectedStop
  }

  func start(config: RecordConfig, path: String) throws {
    try deleteFile(path: path)

    try initAVAudioSession(config: config, manageAudioSession: m_manageAudioSession)

    let url = URL(fileURLWithPath: path)

    let recorder = try AVAudioRecorder(url: url, settings: getOutputSettings(config: config))

    recorder.delegate = self
    recorder.isMeteringEnabled = true
    recorder.prepareToRecord()

    guard recorder.record(), recorder.isRecording else {
      throw RecorderError.error(message: "Recorder failed to start", details: nil)
    }

    m_audioRecorder = recorder
    m_path = path
    self.config = config

    m_onRecord()
  }

  func stop(completionHandler: @escaping (String?) -> ()) {
    m_audioRecorder?.stop()
    m_audioRecorder = nil

    completionHandler(m_path)
    m_onStop()

    m_path = nil
    config = nil
  }

  func pause() {
    guard let recorder = m_audioRecorder, recorder.isRecording else {
      return
    }

    recorder.pause()
    m_onPause()
  }

  func resume() {
    m_audioRecorder?.record()
    m_onRecord()
  }

  func cancel() throws {
    guard let path = m_path else { return }

    stop { path in }

    try deleteFile(path: path)
  }

  func getAmplitude() -> Float {
    m_audioRecorder?.updateMeters()
    return m_audioRecorder?.averagePower(forChannel: 0) ?? -160
  }

  func dispose() {
    stop { path in }
  }

  func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
    guard m_audioRecorder === recorder else { return }
    m_onUnexpectedStop(!flag)
  }

  func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
    guard m_audioRecorder === recorder else { return }
    m_onUnexpectedStop(true)
  }

  private func deleteFile(path: String) throws {
    do {
      let fileManager = FileManager.default

      if fileManager.fileExists(atPath: path) {
        try fileManager.removeItem(atPath: path)
      }
    } catch {
      throw RecorderError.error(message: "Failed to delete previous recording", details: error.localizedDescription)
    }
  }
}
