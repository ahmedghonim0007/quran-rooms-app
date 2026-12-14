import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:http/http.dart' as http;

import 'data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One moshaf (recitation edition) of a reciter, straight from the mp3quran v3 API.
class Moshaf {
  Moshaf({required this.id, required this.name, required this.server, required this.surahs});

  final int id;
  final String name;
  final String server; // ends with '/'
  final List<int> surahs; // surah numbers this edition actually has

  String url(int surah) => '$server${surah.toString().padLeft(3, '0')}.mp3';

  factory Moshaf.fromJson(Map<String, dynamic> j) {
    final server = (j['server'] as String? ?? '');
    final raw = (j['surah_list'] as String? ?? '');
    final list = raw
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .where((n) => n >= 1 && n <= 114)
        .toList();
    return Moshaf(
      id: (j['id'] as num?)?.toInt() ?? 0,
      name: (j['name'] as String? ?? '').trim(),
      server: server.endsWith('/') ? server : '$server/',
      surahs: list.isEmpty ? List<int>.generate(114, (i) => i + 1) : list,
    );
  }
}

class Qari {
  Qari({required this.id, required this.name, required this.moshafs});

  final int id;
  final String name;
  final List<Moshaf> moshafs;

  factory Qari.fromJson(Map<String, dynamic> j) => Qari(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: (j['name'] as String? ?? '').trim(),
        moshafs: ((j['moshaf'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Moshaf.fromJson)
            .toList(),
      );
}

const String _api = 'https://www.mp3quran.net/api/v3/reciters?language=ar';
const String _cacheKey = 'qaris_v1';

/// The catalogue that ships inside the app, drawn until a newer one arrives.
const String _kSeed = 'assets/data/qaris.json';

/// Bumped when a background refresh brings a newer catalogue, so the open list
/// redraws with it instead of waiting for him to leave and come back.
final ValueNotifier<int> qarisTick = ValueNotifier<int>(0);

Future<List<Qari>>? _pending;
bool _refreshing = false;

/// All reciters. The catalogue on the phone is served at any age, so the list
/// opens at once however old it is, and a stale one is refreshed behind the
/// list; only a phone with no catalogue at all waits on the network.
Future<List<Qari>> loadQaris({bool force = false}) {
  if (!force && _pending != null) return _pending!;
  _pending = _load(force: force);
  return _pending!;
}

Future<List<Qari>> _load({bool force = false}) async {
  final p = await SharedPreferences.getInstance();
  final cached = p.getString(_cacheKey);
  final stamp = p.getInt('${_cacheKey}_ts') ?? 0;
  final fresh = DateTime.now().millisecondsSinceEpoch - stamp < 24 * 3600 * 1000;
  final have = cached != null && cached.isNotEmpty;
  if (have && !force) {
    List<Qari> list;
    try {
      list = _parse(cached);
    } catch (_) {
      list = const <Qari>[];
    }
    if (list.isNotEmpty) {
      // Nothing waits on the network here: the list he sees is the one on the
      // phone, and a newer one replaces it when it arrives.
      if (!fresh) _refresh(p);
      return list;
    }
  }
  // A phone that has never had the catalogue draws the copy that ships inside
  // the app, so the section opens at once with no network at all; the newer
  // one replaces it in the background.
  if (!have) {
    try {
      final body = await rootBundle.loadString(_kSeed);
      final list = _parse(body);
      if (list.isNotEmpty) {
        _refresh(p);
        return list;
      }
    } catch (_) {}
  }
  try {
    final r = await http.get(Uri.parse(_api)).timeout(const Duration(seconds: 25));
    if (r.statusCode == 200) {
      final body = utf8.decode(r.bodyBytes);
      final list = _parse(body);
      if (list.isNotEmpty) {
        await p.setString(_cacheKey, body);
        await p.setInt('${_cacheKey}_ts', DateTime.now().millisecondsSinceEpoch);
        return list;
      }
    }
  } catch (_) {}
  if (have) {
    try {
      return _parse(cached);
    } catch (_) {}
  }
  throw Exception('qaris');
}

/// The silent refresh: no spinner, no await by the list, and the page redraws
/// through [qarisTick] when the newer catalogue is stored.
void _refresh(SharedPreferences p) {
  if (_refreshing) return;
  _refreshing = true;
  () async {
    try {
      final r = await http.get(Uri.parse(_api)).timeout(const Duration(seconds: 25));
      if (r.statusCode != 200) return;
      final body = utf8.decode(r.bodyBytes);
      final list = _parse(body);
      if (list.isEmpty) return;
      await p.setString(_cacheKey, body);
      await p.setInt('${_cacheKey}_ts', DateTime.now().millisecondsSinceEpoch);
      _pending = Future<List<Qari>>.value(list);
      qarisTick.value++;
    } catch (_) {
      // A refresh that fails changes nothing: the list on the phone stays.
    } finally {
      _refreshing = false;
    }
  }();
}

List<Qari> _parse(String body) {
  final j = jsonDecode(body);
  final raw = (j is Map ? j['reciters'] : null) as List?;
  if (raw == null) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(Qari.fromJson)
      .where((q) => q.name.isNotEmpty && q.moshafs.isNotEmpty)
      .toList();
}
