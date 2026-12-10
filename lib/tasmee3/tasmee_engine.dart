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

/// What the microphone path is doing, for the screen and for the log.
class TasmeeStatus {
  const TasmeeStatus({
    required this.frames,
    required this.segments,
    required this.heardRuns,
    required this.lastRms,
    required this.lastWords,
    required this.lastError,
  });

  final int frames;
  final int segments;
  final int heardRuns;
  final double lastRms;
  final String lastWords;
  final String? lastError;
}

/// A running log of تسميع's path, kept in memory for the screen and in a file
/// for the times a phone misbehaves where nobody can watch it.
class TasmeeLog {
  static final List<String> lines = <String>[];
  static File? _file;

  static void attach(File f) => _file = f;

  static void add(String line) {
    final stamp = DateTime.now().toIso8601String().substring(11, 19);
    lines.add('$stamp $line');
    if (lines.length > 400) lines.removeAt(0);
    try {
      _file?.writeAsStringSync('$stamp $line\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  static String get text => lines.join('\n');
}

/// Decodes a 16-bit mono PCM wav into the samples the recognizer wants, so a
/// clip inside the app can be run through the same path as the microphone.
Float32List wavSamples(Uint8List b) {
  var i = 12;
  while (i + 8 <= b.length) {
    final id = String.fromCharCodes(b.sublist(i, i + 4));
    final size = ByteData.sublistView(b, i + 4, i + 8).getUint32(0, Endian.little);
    if (id == 'data') {
      final end = math.min(b.length, i + 8 + size);
      final n = (end - (i + 8)) ~/ 2;
      final out = Float32List(n);
      final v = ByteData.sublistView(b, i + 8, i + 8 + n * 2);
      for (var k = 0; k < n; k++) {
        out[k] = v.getInt16(k * 2, Endian.little) / 32768.0;
      }
      return out;
    }
    i += 8 + size + (size.isOdd ? 1 : 0);
  }
  return Float32List(0);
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
    TasmeeLog.add('model on disk: ${path ?? "missing"}');
    path ??= await TasmeeModel.download(onProgress: onProgress);
    final tokens = await TasmeeModel.tokensPath();
    TasmeeLog.add('model: $path tokens: $tokens');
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
  TasmeeListener({
    required this.engine,
    required this.onWords,
    this.onStatus,
  });

  final TasmeeEngine engine;
  final void Function(List<String> words) onWords;

  /// Called as the microphone path moves: what arrived, how much of it closed
  /// into a segment, what the recognizer said, and any error. The page shows
  /// it, so a silent failure is never silent.
  final void Function(TasmeeStatus status)? onStatus;

  /// What the page shows while he recites.
  int frames = 0;
  int segments = 0;
  int heardRuns = 0;
  double lastRms = 0;
  String lastWords = '';
  String? lastError;

  void _report() => onStatus?.call(TasmeeStatus(
        frames: frames,
        segments: segments,
        heardRuns: heardRuns,
        lastRms: lastRms,
        lastWords: lastWords,
        lastError: lastError,
      ));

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
    final allowed = await _rec.hasPermission();
    TasmeeLog.add('mic permission: $allowed');
    if (!allowed) {
      lastError = 'microphone permission not granted';
      _report();
      throw StateError('microphone permission not granted');
    }
    await engine.prepare();
    TasmeeLog.add('engine ready: ${engine.ready}');
    running = true;
    final stream = await _rec.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: sampleRate,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
    ));
    _sub = stream.listen(_onBytes, onError: (Object e) {
      lastError = 'record stream: $e';
      TasmeeLog.add(lastError!);
      _report();
    });
    TasmeeLog.add('recording started at $sampleRate Hz');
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
      frames++;
      lastRms = rms;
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
    segments++;
    _report();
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
      heardRuns++;
      lastWords = words.join(' ');
      TasmeeLog.add('segment ${samples.length ~/ 16}ms -> ${words.length} words: $lastWords');
      _report();
      if (words.isNotEmpty) onWords(words);
    } catch (e) {
      // A failed segment is dropped: the next pause brings the next one, and
      // the page never stalls because one chunk of audio did not decode. But
      // the reason is kept, because a silent drop is a bug nobody can find.
      lastError = '$e';
      TasmeeLog.add('segment failed: $e');
      _report();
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

/// Two recognizers behind one engine: Quran Lab's model first, the letters-only
/// quran-asr-small for any take it cannot turn into Arabic words.
///
/// Quran Lab is the better listener, but its take can come back as phonemes or
/// letters when it loses the recitation. A take with no Arabic word in it is no
/// use to تسميع, so the same audio goes through the letters-only model instead
/// of reaching the page as nonsense.
class HybridEngine implements TasmeeEngine {
  HybridEngine(this.primary, this.fallback);

  final TasmeeEngine primary;
  final TasmeeEngine fallback;
  bool _primaryDown = false;

  @override
  bool get ready => primary.ready || fallback.ready;

  @override
  Future<void> prepare({void Function(double progress)? onProgress}) async {
    try {
      await primary.prepare(onProgress: onProgress);
    } catch (e) {
      _primaryDown = true;
      TasmeeLog.add('primary prepare failed: $e');
    }
    await fallback.prepare(onProgress: onProgress);
  }

  static bool _usable(List<String> words) =>
      words.any((w) => tasmeeNorm(w).isNotEmpty);

  @override
  Future<List<String>> heard(Float32List samples) async {
    if (!_primaryDown) {
      try {
        final w = await primary.heard(samples);
        if (_usable(w)) return w;
        TasmeeLog.add('primary take unusable: ${w.take(8).join(" ")}');
      } catch (e) {
        TasmeeLog.add('primary take failed: $e');
      }
    }
    return fallback.heard(samples);
  }

  @override
  void dispose() {
    primary.dispose();
    fallback.dispose();
  }
}
