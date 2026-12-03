// Live wallpapers from David's Cloudflare bucket. Made by Claude (2026-10-17).
// The local server builds the list from the bucket (GET /api/themes, see tools/collider_server.py themes()).
// The last list is kept on this device so the market opens at once; a fresh one replaces it when it arrives.
import '../../core/api/collider_api.dart';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/theme_def.dart';
import 'theme_blur_cache.dart';

class ThemeCloud extends ChangeNotifier {
  ThemeCloud._();
  static final ThemeCloud instance = ThemeCloud._();

  static const _prefsKey = 'theme_cloud_v1';
  List<WallpaperTheme> _themes = const [];
  bool _started = false;

  /// True when the list could not be read. The market says so in plain words instead of waiting.
  bool _failed = false;
  bool get failed => _failed;

  /// The live wallpapers, empty until the first list has been read.
  List<WallpaperTheme> get themes => _themes;

  Future<void> init() async {
    if (_started) return;
    _started = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_prefsKey);
      if (cached != null) _set(_parse(cached));
    } catch (_) {}
    await _fetch();
  }

  /// Reads the list again. The market calls this when the reader asks for it.
  Future<void> reload() async {
    _failed = false;
    notifyListeners();
    await _fetch();
  }

  static const _workerListUrl = 'https://collider-themes.ebridavid.workers.dev/';
  static const _r2Public = 'https://pub-6263d41408f145baa5b058378744d787.r2.dev/';
  static const _mediaEdge = 'https://collider-media.ebridavid.workers.dev/';

  static String _edge(String u) =>
      u.startsWith(_r2Public) ? '$_mediaEdge${u.substring(_r2Public.length)}' : u;

  Future<void> _fetch() async {
    try {
      final r = await Dio().get<String>('${ColliderApi.base}/api/themes', options: Options(responseType: ResponseType.plain));
      final body = r.data ?? '';
      final fresh = _parse(body);
      if (fresh.isNotEmpty) {
        _failed = false;
        _set(fresh);
        (await SharedPreferences.getInstance()).setString(_prefsKey, body);
        return;
      }
    } catch (e) {
      debugPrint('ThemeCloud proxy: $e');
    }
    try {
      final r = await Dio().get<String>(_workerListUrl, options: Options(responseType: ResponseType.plain));
      final raw = r.data ?? '';
      final direct = _parseWorkerListing(raw);
      if (direct.isNotEmpty) {
        _failed = false;
        _set(direct);
        return;
      }
    } catch (e) {
      debugPrint('ThemeCloud direct: $e');
    }
    if (_themes.isEmpty) {
      _failed = true;
      notifyListeners();
    }
  }

  static List<WallpaperTheme> _parseWorkerListing(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) return const [];
    final re = RegExp(r'^(\d{2,4})[\s._-]+(.+?)\.(mp4|mov|webm|jpg|jpeg|png|webp|mp3|m4a|wav)$', caseSensitive: false);
    final groups = <String, Map<String, dynamic>>{};
    for (final rawItem in decoded) {
      if (rawItem is! Map) continue;
      final name = '${rawItem['name'] ?? ''}';
      final url = _edge('${rawItem['url'] ?? ''}');
      final kind = '${rawItem['kind'] ?? ''}'.toLowerCase();
      final m = re.firstMatch(name);
      if (m == null || url.isEmpty) continue;
      final id = m.group(1)!;
      final title = m.group(2)!.replaceAll(RegExp(r'\s*\(v\d+\)\s*$', caseSensitive: false), '').trim();
      final g = groups.putIfAbsent(id, () => {'id': id, 'name': title, 'tracks': <Map<String, String>>[]});
      if (kind == 'video' || name.toLowerCase().endsWith('.mp4')) {
        g['video'] ??= url;
      } else if (kind == 'image' || RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false).hasMatch(name)) {
        g['poster'] ??= url;
      } else if (kind == 'audio' || RegExp(r'\.(mp3|m4a|wav)$', caseSensitive: false).hasMatch(name)) {
        (g['tracks'] as List<Map<String, String>>).add({'title': title, 'url': url});
      }
    }
    final out = <WallpaperTheme>[];
    final keys = groups.keys.toList()..sort();
    for (final k in keys) {
      final g = groups[k]!;
      final video = g['video'] as String?;
      if (video == null || video.isEmpty) continue;
      final poster = (g['poster'] as String?) ?? '';
      final tracksList = g['tracks'] as List<Map<String, String>>;
      out.add(WallpaperTheme(
        id: k,
        name: g['name'] as String,
        assetPath: poster,
        videoPath: video,
        isPremium: true,
        tier: '',
        creator: '',
        collection: '',
        productId: 'collider.theme.$k',
        priceLabel: r'$4.99',
        tracks: [
          for (int i = 0; i < tracksList.length; i++)
            AmbientTrack(number: i + 1, title: tracksList[i]['title'] ?? '', duration: '', mood: '', audioUrl: tracksList[i]['url']),
        ],
      ));
    }
    return out;
  }

  void _set(List<WallpaperTheme> t) {
    if (t.isEmpty) return;
    _themes = t;
    notifyListeners();
  }

  static List<WallpaperTheme> _parse(String body) {
    final out = <WallpaperTheme>[];
    final list = jsonDecode(body);
    if (list is! List) return out;
    for (final j in list) {
      if (j is! Map || j['video'] is! String) continue;
      final poster = (j['poster'] as String?) ?? '';
      final tracks = <AmbientTrack>[
        for (final (i, t) in ((j['tracks'] as List?) ?? const []).indexed)
          if (t is Map && t['url'] is String)
            AmbientTrack(number: i + 1, title: (t['title'] as String?) ?? '', duration: '', mood: '', audioUrl: t['url'] as String),
      ];
      out.add(WallpaperTheme(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? '',
        assetPath: poster,
        videoPath: j['video'] as String,
        isPremium: true,
        tier: '',
        creator: '',
        collection: '',
        productId: j['productId'] as String?,
        priceLabel: j['price'] as String?,
        tracks: tracks,
      ));
    }
    return out;
  }
}
