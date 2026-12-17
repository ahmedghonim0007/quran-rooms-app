/// On-device picture check, chosen at compile time.
///
/// The classifier is a TensorFlow Lite model, and TensorFlow Lite has no web
/// build: importing it for the web target fails the whole compile. The web
/// build therefore gets the stub, which accepts every picture, and only the
/// Android build runs the real check.
export 'photo_check_io.dart' if (dart.library.html) 'photo_check_web.dart';
