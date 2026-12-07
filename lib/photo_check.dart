import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

/// On-device check of a profile picture before it is accepted.
///
/// The model is the MIT-licensed NSFW MobileNetV2 classifier (input
/// [1,224,224,3] float32 divided by 255, softmax over
/// drawings / hentai / neutral / porn / sexy). Anything above [threshold] on
/// the three explicit classes is refused, and so is a picture that cannot be
/// decoded as an image at all.
class PhotoCheck {
  static Interpreter? _interp;
  static bool _tried = false;

  /// Sum of hentai + porn + sexy above this is refused.
  static const double threshold = 0.70;

  static Future<Interpreter?> _model() async {
    if (_tried) return _interp;
    _tried = true;
    try {
      final data = await rootBundle.load('assets/nsfw.tflite');
      _interp = Interpreter.fromBuffer(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        options: InterpreterOptions()..threads = 2,
      );
    } catch (_) {
      _interp = null;
    }
    return _interp;
  }

  /// Returns null when the picture is fine, or a short Arabic reason when it is
  /// not. A model that fails to load does not block the user: only a picture
  /// that is clearly explicit, or not a picture at all, is refused.
  static Future<String?> checkFile(String path) async {
    Uint8List bytes;
    try {
      final f = File(path);
      if (!f.existsSync()) return 'مش قادرين نقرا الصورة دي. اختار صورة تانية.';
      bytes = await f.readAsBytes();
    } catch (_) {
      return 'مش قادرين نقرا الصورة دي. اختار صورة تانية.';
    }
    return checkBytes(bytes);
  }

  static Future<String?> checkBytes(Uint8List bytes) async {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (decoded == null) {
      return 'الملف ده مش صورة صالحة. اختار صورة عادية تانية.';
    }
    final interp = await _model();
    if (interp == null) return null;

    final input = _input(decoded);
    final output = List.filled(1 * 5, 0.0).reshape([1, 5]);
    try {
      interp.run(input, output);
    } catch (_) {
      return null;
    }
    final scores = (output[0] as List).cast<num>();
    final explicit = scores[1].toDouble() + scores[3].toDouble() + scores[4].toDouble();
    if (explicit >= threshold) {
      return 'الصورة دي مش مناسبة. اختار صورة عادية تانية.';
    }
    return null;
  }

  /// 224x224 RGB float32 in 0..1, laid out as [1,224,224,3].
  static List<List<List<List<double>>>> _input(img.Image src) {
    final resized = img.copyResize(src, width: 224, height: 224, interpolation: img.Interpolation.linear);
    return List.generate(1, (_) {
      return List.generate(224, (y) {
        return List.generate(224, (x) {
          final p = resized.getPixel(x, y);
          return <double>[p.r / 255.0, p.g / 255.0, p.b / 255.0];
        });
      });
    });
  }
}
