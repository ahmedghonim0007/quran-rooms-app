import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

import 'tasmee_core.dart';

/// The recognizer behind تسميع.
///
/// Everything above this line works in folded letters: the engine only has to
/// hand back what it heard as words. Swapping the model — the letters-only
/// quran-asr-small today, a phoneme-and-tajweed model later — is a change here
/// and nowhere else.
abstract class TasmeeEngine {
  /// True once the weights are on the device and the recognizer is ready.
  bool get ready;

  /// Brings the model up, downloading it the first time. [onProgress] goes 0 to
  /// 1 while the weights download.
  Future<void> prepare({void Function(double progress)? onProgress});

  /// The words heard in [samples], 16 kHz mono float.
  Future<List<String>> heard(Float32List samples);

  void dispose();
}

/// Where the weights live on the device.
class TasmeeModel {
  static const String base =
      'https://github.com/ahmedghonim0007/quran-rooms-app/releases/download/asr-model';

  static const String modelFile = 'model.int8.onnx';
  static const String tokensFile = 'tokens.txt';

  /// The size the download must reach before it counts as complete, so a cut
  /// connection is retried instead of feeding a half file to the recognizer.
  static const int modelBytes = 36081762;

  static Future<Directory> _dir() async {
    final root = await getApplicationSupportDirectory();
    final d = Directory('${root.path}/tasmee');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<String?> modelPath() async {
    final d = await _dir();
    final f = File('${d.path}/$modelFile');
    if (await f.exists() && await f.length() == modelBytes) return f.path;
    return null;
  }

  static Future<String> tokensPath() async {
    final d = await _dir();
    final f = File('${d.path}/$tokensFile');
    if (await f.exists()) return f.path;
    final bytes = await http.readBytes(Uri.parse('$base/$tokensFile'));
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  /// Downloads the weights, reporting how far it has got. A part file is kept
  /// and resumed from where it stopped, so a dropped connection costs only the
  /// bytes it lost.
  static Future<String> download({void Function(double)? onProgress}) async {
    final d = await _dir();
    final target = File('${d.path}/$modelFile');
    if (await target.exists() && await target.length() == modelBytes) {
      onProgress?.call(1);
      return target.path;
    }
    final part = File('${d.path}/$modelFile.part');
    var have = await part.exists() ? await part.length() : 0;
    if (have > modelBytes) {
      await part.delete();
      have = 0;
    }
    final req = http.Request('GET', Uri.parse('$base/$modelFile'));
    if (have > 0) req.headers['range'] = 'bytes=$have-';
    final res = await http.Client().send(req);
    if (res.statusCode != 200 && res.statusCode != 206) {
      throw HttpException('model download failed: ${res.statusCode}');
    }
    final total = modelBytes;
    final sink = part.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
    var got = have;
    var lastReport = 0.0;
    await for (final chunk in res.stream) {
      sink.add(chunk);
      got += chunk.length;
      final p = (got / total).clamp(0.0, 1.0);
      if (p - lastReport >= 0.01) {
        lastReport = p;
        onProgress?.call(p);
      }
    }
    await sink.close();
    if (got != modelBytes) {
      throw const HttpException('model download incomplete');
    }
    await part.rename(target.path);
    onProgress?.call(1);
    return target.path;
  }
}

/// The letters-only model: quran-asr-small, int8, run by sherpa-onnx.
class QariEngine implements TasmeeEngine {
  so.OfflineRecognizer? _rec;
  bool _ready = false;

  @override
  bool get ready => _ready;

  @override
  Future<void> prepare({void Function(double progress)? onProgress}) async {
    if (_ready) return;
    var path = await TasmeeModel.modelPath();
    path ??= await TasmeeModel.download(onProgress: onProgress);
    final tokens = await TasmeeModel.tokensPath();
    so.initBindings();
    _rec = so.OfflineRecognizer(
      so.OfflineRecognizerConfig(
        model: so.OfflineModelConfig(
          zipformerCtc: so.OfflineZipformerCtcModelConfig(model: path),
          tokens: tokens,
          numThreads: 2,
          debug: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<List<String>> heard(Float32List samples) async {
    final rec = _rec;
    if (rec == null) return const <String>[];
    final stream = rec.createStream();
    stream.acceptWaveform(samples: samples, sampleRate: 16000);
    rec.decode(stream);
    final text = rec.getResult(stream).text.trim();
    stream.free();
    if (text.isEmpty) return const <String>[];
    return text
        .split(RegExp(r'\s+'))
        .map(tasmeeNorm)
        .where((w) => w.isNotEmpty)
        .toList();
  }

  @override
  void dispose() {
    _rec?.free();
    _rec = null;
    _ready = false;
  }
}

/// Listening: the microphone in, segments out.
///
/// تسميع does not need the whole page at once, and a recognizer that waits for
/// silence is what keeps the words arriving while he recites: a segment closes
/// on the pause after it, is recognised, and its words go up to be lined up
/// with the page.
class TasmeeListener {
  TasmeeListener({required this.engine, required this.onWords});

  final TasmeeEngine engine;
  final void Function(List<String> words) onWords;

  static const int sampleRate = 16000;

  /// How quiet counts as a pause, and how long it must last.
  static const double pauseRms = 0.012;
  static const int pauseFrames = 8; // 8 x 30 ms
  static const int minSpeechFrames = 6;
  static const int maxSegmentSeconds = 20;

  final AudioRecorder _rec = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  final List<double> _seg = <double>[];
  final List<double> _carry = <double>[];
  int _quiet = 0;
  int _voiced = 0;
  bool _busy = false;
  bool running = false;

  Future<void> start() async {
    if (running) return;
    if (!await _rec.hasPermission()) {
      throw StateError('microphone permission not granted');
    }
    await engine.prepare();
    running = true;
    final stream = await _rec.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: sampleRate,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
    ));
    _sub = stream.listen(_onBytes);
  }

  void _onBytes(Uint8List bytes) {
    // PCM 16-bit little endian, mono.
    final n = bytes.length ~/ 2;
    if (n == 0) return;
    final view = ByteData.sublistView(bytes);
    for (var i = 0; i < n; i++) {
      final v = view.getInt16(i * 2, Endian.little) / 32768.0;
      _seg.add(v);
    }
    // Judge the tail of what arrived in 30 ms frames.
    const frame = sampleRate * 30 ~/ 1000;
    while (_seg.length >= frame) {
      final head = _seg.sublist(0, frame);
      _seg.removeRange(0, frame);
      var sum = 0.0;
      for (final v in head) {
        sum += v * v;
      }
      final rms = math.sqrt(sum / head.length);
      if (rms >= pauseRms) {
        _voiced++;
        _quiet = 0;
      } else {
        _quiet++;
      }
      _carry.addAll(head);
      if (_carry.length > sampleRate * maxSegmentSeconds) {
        _flush();
        continue;
      }
      if (_voiced >= minSpeechFrames && _quiet >= pauseFrames) {
        _flush();
      }
    }
  }

  void _flush() {
    if (_carry.isEmpty) return;
    final samples = Float32List.fromList(_carry);
    _carry.clear();
    _quiet = 0;
    _voiced = 0;
    if (samples.length < sampleRate ~/ 4) return;
    _run(samples);
  }

  Future<void> _run(Float32List samples) async {
    if (_busy) return;
    _busy = true;
    try {
      final words = await engine.heard(samples);
      if (words.isNotEmpty) onWords(words);
    } catch (_) {
      // A failed segment is dropped: the next pause brings the next one, and
      // the page never stalls because one chunk of audio did not decode.
    } finally {
      _busy = false;
    }
  }

  Future<void> stop() async {
    running = false;
    await _sub?.cancel();
    _sub = null;
    try {
      await _rec.stop();
    } catch (_) {}
    if (_carry.isNotEmpty) _flush();
  }

  Future<void> dispose() async {
    await stop();
    await _rec.dispose();
  }
}
