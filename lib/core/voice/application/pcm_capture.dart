import 'voice_ports.dart';

abstract interface class PcmCapture {
  Future<bool> requestPermission();
  Future<Stream<List<int>>> startPcm(int attempt);
  Future<void> stopPcm();
  Stream<VoiceInterruption> get interruptions;
}
