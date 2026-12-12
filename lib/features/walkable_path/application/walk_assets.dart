import '../../../core/retained_picture.dart';

abstract interface class WalkAssets {
  Future<Map<String, dynamic>> loadNetwork();
  Future<RetainedPicture> loadVector(String asset);
}
