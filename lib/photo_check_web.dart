/// Web stand-in for the on-device picture check.
///
/// There is no TensorFlow Lite on the web, so the check cannot run there. It
/// reports every picture as fine instead of failing the compile, and the
/// Android build keeps the real classifier.
class PhotoCheck {
  static const double threshold = 0.70;

  static Future<String?> checkFile(String path) async => null;

  static Future<String?> checkBytes(List<int> bytes) async => null;
}
