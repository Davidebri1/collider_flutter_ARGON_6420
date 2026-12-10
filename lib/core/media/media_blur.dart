import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's one blur switch (2026-12-02).
///
/// Blur is not a layer that keeps working: when it is on, the wallpaper is paused and
/// the last frame stands in as a still snapshot, and one blur pass is drawn over that
/// snapshot. Nothing is decoded, sampled or processed while the switch is on.
class MediaBlur {
  MediaBlur._();

  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  static const String _prefsKey = 'media_blur_v1';
  static bool _loaded = false;

  /// Reads the saved switch once at startup.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_prefsKey) ?? true;
    } catch (e) {
      debugPrint('MediaBlur.load failed: $e');
    }
  }

  /// Turns the switch and remembers it.
  static Future<void> set(bool on) async {
    enabled.value = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, on);
    } catch (e) {
      debugPrint('MediaBlur.set failed: $e');
    }
  }
}
