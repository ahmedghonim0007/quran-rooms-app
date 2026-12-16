/// ترتيل: the app listens to him recite and follows him along the page.
///
/// The hearing is done by a Quran-trained model that runs on the phone itself:
/// sherpa-onnx and a 33M-parameter Conformer-CTC trained only on recitation
/// (MIT licence, 36 MB int8, from Abdou/quran-asr-small). Nothing leaves the
/// phone and nothing is downloaded at run time, so it works with no internet
/// and costs no data.
///
/// The model writes bare Uthmani letters, so it is asked one stretch at a time:
/// the microphone is watched for the pauses in his breathing, and each stretch
/// between two pauses is decoded on its own. That keeps the work small enough
/// for a weak phone and puts the words on the page as he finishes them.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// The model that ships with the app.
const String kTartilModel = 'assets/tartil/model.int8.onnx';
const String kTartilTokens = 'assets/tartil/tokens.txt';

/// The microphone is read in 16 kHz mono 16-bit, which is what the model wants.
const int kTartilRate = 16000;

/// A block of audio the voice gate looks at, 30 ms.
const int _block = kTartilRate * 30 ~/ 1000;

/// The gate that decides what is speech and what is the room. The floor is
/// learned as he reads: a quiet phone with the gain off can sit well under a
/// fixed threshold, and a gate set too high swallows the recitation whole and
/// looks exactly like a phone that cannot hear. So the gate follows the room
/// and never rises above [_gateMin].
const double _gateFloor = 0.0035;
const double _gateMin = 0.0055;

/// How long a silence ends a stretch: two thirds of a second, long enough for a
/// breath between two ayat and short enough that the words land while he is
/// still reciting.
const int _silenceBlocks = 22;

/// The shortest stretch worth decoding, so a cough is not sent to the model.
const int _minSpeechBlocks = 6;

/// The longest stretch, so a man reciting without a pause still gets words
/// while he goes.
const int _maxBlocks = 320; // 9.6 s

/// The engine: one model loaded once, one microphone, and the stretches of
/// recitation it hears.
class TartilEngine {
  Isolate? _iso;
  SendPort? _toWorker;
  ReceivePort? _fromWorker;
  Completer<void>? _loaded;
  bool _ready = false;

  AudioRecorder? _mic;
  StreamSubscription<Uint8List>? _sub;

  final List<String> _heard = <String>[];

  int _quietRun = 0;
  bool _busy = false;
  bool _listening = false;

  /// What the model has heard so far, in order, as it wrote it.
  List<String> get heard => List<String>.unmodifiable(_heard);

  /// How much audio the microphone has actually handed over since the start,
  /// in 30 ms blocks. Zero after a few seconds means the mic is open but deaf.
  int get blocks => _blocks;
  int _blocks = 0;

  bool get listening => _listening;

  /// Called after every stretch that added words.
  void Function(List<String> heard)? onHeard;

  /// Called when something stopped the listening; the text is his to show.
  void Function(String why)? onError;

  /// What the engine can say about itself, for the line under the microphone
  /// when no words are coming: the model file, whether it opened, how much
  /// sound has arrived and what the last failure was.
  String get diagnostic {
    final parts = <String>[
      'model ${_ready ? 'open' : 'closed'}',
      if (_modelBytes > 0) '${(_modelBytes / 1024 / 1024).round()}MB',
      'audio ${(_blocks * _block / kTartilRate).round()}s',
      'decodes $_decodes',
      'words ${_heard.length}',
      if (_lastError.isNotEmpty) 'err $_lastError',
    ];
    return parts.join(' · ');
  }

  int _modelBytes = 0;
  String _lastError = '';
  int _decodes = 0;

  /// Loads the model once. Safe to call more than once.
  Future<void> load() {
    if (_ready) return Future<void>.value();
    final waiting = _loaded;
    if (waiting != null) return waiting.future;
    final done = Completer<void>();
    _loaded = done;
    _spawn().then((_) {
      _ready = true;
      if (!done.isCompleted) done.complete();
    }).catchError((Object e) {
      _loaded = null;
      if (!done.isCompleted) done.completeError(e);
    });
    return done.future;
  }

  Future<void> _spawn() async {
    final model = await _file(kTartilModel, 'tartil_model.onnx');
    final tokens = await _file(kTartilTokens, 'tartil_tokens.txt');
    final port = ReceivePort();
    _fromWorker = port;
    final ready = Completer<SendPort>();
    port.listen((msg) {
      if (msg is SendPort) {
        _toWorker = msg;
        if (!ready.isCompleted) ready.complete(msg);
      } else if (msg is String) {
        _take(msg);
      }
    });
    _iso = await Isolate.spawn(_workerMain, <Object?>[
      port.sendPort,
      model,
      tokens,
    ]);
    await ready.future.timeout(
      const Duration(seconds: 25),
      onTimeout: () => throw StateError('the model did not open'),
    );
  }

  /// Copies a model file out of the app's assets the first time it is needed:
  /// the recogniser reads from the file system, not from the bundle.
  Future<String> _file(String asset, String name) async {
    final dir = await getApplicationSupportDirectory();
    final target = File('${dir.path}/$name');
    final data = await rootBundle.load(asset);
    final want = data.lengthInBytes;
    if (asset.endsWith('.onnx')) _modelBytes = want;
    if (await target.exists() && await target.length() == want) {
      return target.path;
    }
    await target.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, want),
      flush: true,
    );
    return target.path;
  }

  /// Starts listening. Returns false when the microphone was refused.
  Future<bool> start() async {
    if (_listening) return true;
    await load();
    final mic = _mic ??= AudioRecorder();
    if (!await mic.hasPermission()) {
      onError?.call('microphone');
      return false;
    }
    _raw.clear();
    _pending.clear();
    _heard.clear();
    _quietRun = 0;
    _speechBlocks = 0;
    _blocks = 0;
    _floor = _gateFloor;
    final stream = await mic.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: kTartilRate,
        numChannels: 1,
        autoGain: true,
        echoCancel: false,
        noiseSuppress: false,
      ),
    );
    _listening = true;
    _sub = stream.listen(_onAudio, onError: (Object e) {
      onError?.call('stream');
      stop();
    });
    return true;
  }

  /// Stops listening, and decodes whatever was in the air.
  Future<void> stop() async {
    if (!_listening) return;
    _listening = false;
    await _sub?.cancel();
    _sub = null;
    try {
      await _mic?.stop();
    } catch (_) {}
    if (_speechBlocks >= _minSpeechBlocks) {
      await _decode(List<double>.from(_pending));
    }
    _pending.clear();
    _raw.clear();
    _speechBlocks = 0;
    _quietRun = 0;
  }

  /// Closes the model and the microphone for good.
  Future<void> dispose() async {
    await stop();
    _toWorker?.send('stop');
    _fromWorker?.close();
    _iso?.kill(priority: Isolate.immediate);
    _iso = null;
    _toWorker = null;
    _ready = false;
    _loaded = null;
    try {
      await _mic?.dispose();
    } catch (_) {}
    _mic = null;
  }

  void _onAudio(Uint8List bytes) {
    if (!_listening) return;
    final samples = bytes.buffer.asInt16List(
      bytes.offsetInBytes,
      bytes.lengthInBytes ~/ 2,
    );
    for (var i = 0; i < samples.length; i++) {
      _raw.add(samples[i] / 32768.0);
    }
    // Whole blocks only: the gate counts speech and quiet in 30 ms steps.
    while (_raw.length >= _block) {
      final block = _raw.sublist(0, _block);
      _raw.removeRange(0, _block);
      _blocks++;
      var sum = 0.0;
      for (final s in block) {
        sum += s * s;
      }
      final rms = math.sqrt(sum / block.length);
      _pending.addAll(block);
      final gate = math.max(_gateMin, _floor * 2.5);
      if (rms >= gate) {
        _speechBlocks++;
        _quietRun = 0;
      } else {
        // The room, learned slowly so one loud breath does not raise it.
        _floor = _floor * 0.98 + rms * 0.02;
        if (_speechBlocks > 0) _quietRun++;
      }
      final long = _pending.length >= _maxBlocks * _block;
      final paused = _quietRun >= _silenceBlocks;
      if (long || paused) {
        if (_speechBlocks >= _minSpeechBlocks) {
          _decode(List<double>.from(_pending));
        }
        _pending.clear();
        _speechBlocks = 0;
        _quietRun = 0;
      }
    }
  }

  /// The samples not yet cut into blocks, the stretch being gathered, and how
  /// much of it was speech.
  final List<double> _raw = <double>[];
  final List<double> _pending = <double>[];
  int _speechBlocks = 0;

  /// The room's own loudness, learned while he is quiet.
  double _floor = _gateFloor;

  Future<void> _decode(List<double> samples) async {
    if (_busy) {
      // One stretch at a time: the model is a single worker.
      if (samples.length >= _minSpeechBlocks * _block) _queue.add(samples);
      return;
    }
    _busy = true;
    _decodes++;
    try {
      var piece = samples;
      while (true) {
        final text = await _ask(piece);
        if (text.trim().isNotEmpty) {
          _heard.addAll(
            text
                .replaceAll('\u2581', ' ')
                .split(RegExp(r'\s+'))
                .where((w) => w.isNotEmpty),
          );
          onHeard?.call(heard);
        }
        if (_queue.isEmpty) break;
        piece = _queue.removeAt(0);
      }
    } finally {
      _busy = false;
    }
  }

  final List<List<double>> _queue = <List<double>>[];

  /// Sends one stretch to the worker and waits for the words.
  Future<String> _ask(List<double> samples) async {
    final to = _toWorker;
    if (to == null) return '';
    final reply = ReceivePort();
    final done = Completer<String>();
    late final StreamSubscription<dynamic> sub;
    sub = reply.listen((msg) {
      if (msg is String && !done.isCompleted) done.complete(msg);
    });
    final f32 = Float32List.fromList(samples);
    // The words come back on this request's own port: the worker answers where
    // it is told to, so two stretches in a row cannot be mistaken for each
    // other and no answer is ever dropped.
    to.send(<Object?>[
      reply.sendPort,
      TransferableTypedData.fromList(<TypedData>[f32]),
    ]);
    var text = await done.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => '',
    );
    await sub.cancel();
    reply.close();
    if (text.startsWith('ERR ')) {
      _lastError = text.substring(4);
      onError?.call('model');
      text = '';
    }
    return text;
  }

  void _take(String text) {
    // The worker answers on the same port it was opened with; the request's own
    // port carries the words, so anything here is not for us.
  }
}

/// The worker: it owns the recogniser, so the page never waits on the model.
Future<void> _workerMain(List<Object?> args) async {
  final reply = args[0] as SendPort;
  final model = args[1] as String;
  final tokens = args[2] as String;
  await sherpa.initBindingsAsync();
  final rec = sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(
      model: sherpa.OfflineModelConfig(
        zipformerCtc: sherpa.OfflineZipformerCtcModelConfig(model: model),
        tokens: tokens,
        numThreads: 2,
        debug: false,
        provider: 'cpu',
      ),
      decodingMethod: 'greedy_search',
    ),
  );
  final inbox = ReceivePort();
  reply.send(inbox.sendPort);
  await for (final msg in inbox) {
    if (msg is String && msg == 'stop') break;
    if (msg is List) {
      final to = msg[0] as SendPort;
      final samples =
          (msg[1] as TransferableTypedData).materialize().asFloat32List();
      var text = '';
      try {
        final stream = rec.createStream();
        stream.acceptWaveform(samples: samples, sampleRate: kTartilRate);
        rec.decode(stream);
        text = rec.getResult(stream).text;
        stream.free();
      } catch (e) {
        // Say it out loud rather than going quiet: the page shows this line.
        to.send('ERR $e');
        continue;
      }
      to.send(text);
    }
  }
  inbox.close();
}
