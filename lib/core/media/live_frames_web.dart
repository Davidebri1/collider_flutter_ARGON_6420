import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// High-efficiency, reference-counted live video frame extractor.
///
/// GPU & Thermal Optimization Architecture:
/// 1. **Bounded Frame Budget**: Caps live cover extraction width (default 540px,
///    preserving aspect ratio) and cadence (default 20fps, max 24fps) so 4K source
///    loops never upload 100MB/s of unnecessary WebGL textures onto small cards.
/// 2. **Blur-Free Hardware-Bilinear Ambient Texture**: When [wantAmbient] is active,
///    maintains a lightweight 112px-wide [ambientFrame] updated at max 10fps.
///    Hardware bilinear upscaling renders a smooth ambient backdrop with ZERO
///    per-frame `ImageFilter.blur` shader passes.
/// 3. **Zero Per-Frame GPU Pipeline Stalls**: Probing for BT.709 `Y=0, U=0, V=0`
///    green-slime macroblock corruption (`getImageData`) runs ONLY on the first 2
///    decoded frames per URL and caches the safe crop ratio in [_cropCache].
/// 4. **Clean Texture & Pool Lifecycle**: Keeps `_maxPoolSize = 2`, disposes replaced
///    `ui.Image` textures immediately, and pauses `<video>` decoders whenever the
///    tab/window is hidden, unfocused, or released.
class LiveFrames {
  static final Map<String, LiveFrames> _pool = {};
  static final Map<String, double> _cropCache = {};
  static const int _maxPoolSize = 5;
  static const int _ambientWidth = 112;
  static const int _minAmbientMs = 100; // max 10fps for ambient backdrop glow
  static bool _lifecycleHooked = false;

  /// Reactive notifier tracking whether the browser window currently has active focus and visibility.
  static final ValueNotifier<bool> windowFocused = ValueNotifier<bool>(true);

  static bool get _isWindowActive {
    try {
      return !web.document.hidden && web.document.hasFocus();
    } catch (_) {
      return !web.document.hidden;
    }
  }

  static void _syncWindowLifecycle(bool active) {
    windowFocused.value = active;
    for (final entry in _pool.values) {
      if (!active) {
        entry._stopWatching();
        entry._v?.pause();
      } else if (!entry._paused && entry._refs > 0) {
        entry._startWatching();
        entry._v?.play().toDart.catchError((_) => null);
      }
    }
  }

  static void _ensureLifecycleHooks() {
    if (_lifecycleHooked) return;
    _lifecycleHooked = true;
    windowFocused.value = _isWindowActive;

    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        _syncWindowLifecycle(_isWindowActive);
      }).toJS,
    );
    web.window.addEventListener(
      'blur',
      ((web.Event _) {
        _syncWindowLifecycle(false);
      }).toJS,
    );
    web.window.addEventListener(
      'focus',
      ((web.Event _) {
        _syncWindowLifecycle(!web.document.hidden);
      }).toJS,
    );
  }

  factory LiveFrames(String url, {int width = 540, int fps = 20, bool wantAmbient = false, bool autoplay = true}) {
    _ensureLifecycleHooks();
    final effWidth = width <= 0 ? 540 : width.clamp(120, 720);
    final effFps = fps <= 0 ? 20 : fps.clamp(6, 24);
    final existing = _pool.remove(url);
    if (existing != null) {
      _pool[url] = existing;
      existing._refs++;
      if (effWidth > existing.width) existing.width = effWidth;
      if (wantAmbient) {
        existing._ambientRefs++;
      }
      if (autoplay) {
        existing.play();
      }
      return existing;
    }

    final unusedKeys = _pool.keys.where((k) => (_pool[k]?._refs ?? 0) <= 0).toList();
    for (final k in unusedKeys) {
      _pool.remove(k)?._destroy();
    }
    while (_pool.length >= _maxPoolSize) {
      final oldestKey = _pool.keys.first;
      _pool.remove(oldestKey)?._destroy();
    }

    final created = LiveFrames._internal(url, width: effWidth, fps: effFps, wantAmbient: wantAmbient, autoplay: autoplay);
    _pool[url] = created;
    return created;
  }

  LiveFrames._internal(this.url, {this.width = 540, int fps = 20, bool wantAmbient = false, bool autoplay = true})
      : _minFrameMs = (1000 / fps.clamp(6, 24)).round(),
        _ambientRefs = wantAmbient ? 1 : 0,
        _paused = !autoplay {
    _cleanCropRatio = _cropCache[url] ?? 1.0;
    _probedFrames = _cropCache.containsKey(url) ? 2 : 0;

    final v = web.document.createElement('video') as web.HTMLVideoElement;
    v.muted = true;
    v.defaultMuted = true;
    v.loop = true;
    v.autoplay = autoplay;
    v.playsInline = true;
    v.setAttribute('muted', '');
    v.setAttribute('playsinline', '');
    v.crossOrigin = 'anonymous';
    v.preload = 'auto';
    final s = v.style;
    s.position = 'fixed';
    s.left = '0';
    s.top = '0';
    s.width = '2px';
    s.height = '2px';
    s.opacity = '0';
    s.pointerEvents = 'none';
    s.zIndex = '-1';
    v.src = url;
    web.document.body?.append(v);

    final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
    _canvas = canvas;
    _ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;

    if (_probedFrames < 2) {
      final probe = web.document.createElement('canvas') as web.HTMLCanvasElement;
      probe.width = _probeSize;
      probe.height = _probeSize;
      _probeCtx = probe.getContext('2d', {'willReadFrequently': true}.jsify())
          as web.CanvasRenderingContext2D?;
    }

    v.addEventListener(
      'loadeddata',
      ((web.Event _) {
        _grab(forceFirstFrame: true);
        if (!windowFocused.value || _paused) {
          v.pause();
        }
      }).toJS,
    );
    if (windowFocused.value && autoplay) {
      v.play().toDart.catchError((_) => null);
    }
    _v = v;
    if (windowFocused.value && autoplay) {
      _startWatching();
    }
  }

  static const int _probeSize = 64;

  final String url;
  int width;
  final int _minFrameMs;
  int _refs = 1;
  int _ambientRefs;

  final ValueNotifier<ui.Image?> frame = ValueNotifier(null);
  final ValueNotifier<ui.Image?> ambientFrame = ValueNotifier(null);
  web.HTMLVideoElement? _v;
  web.HTMLCanvasElement? _canvas;
  web.CanvasRenderingContext2D? _ctx;
  web.HTMLCanvasElement? _ambCanvas;
  web.CanvasRenderingContext2D? _ambCtx;
  web.CanvasRenderingContext2D? _probeCtx;
  int? _watching;
  late final JSFunction _onFrameJs = _onFrame.toJS;
  bool _busy = false;
  bool _paused = false;
  double _cleanCropRatio = 1.0;
  int _probedFrames = 0;
  int _lastGrabMs = 0;
  int _lastAmbientMs = 0;

  void _startWatching() {
    final v = _v;
    if (v == null || _watching != null || _paused || !windowFocused.value) return;
    try {
      _watching = v.requestVideoFrameCallback(_onFrameJs);
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
  }

  void _onFrame(JSNumber now, JSObject meta) {
    _watching = null;
    if (_v == null || _refs <= 0 || _paused || !windowFocused.value) return;
    final ms = DateTime.now().millisecondsSinceEpoch;
    if (frame.value == null || ms - _lastGrabMs >= _minFrameMs) {
      _grab();
    }
    if (!_paused && windowFocused.value) _startWatching();
  }

  void _stopWatching() {
    final id = _watching;
    _watching = null;
    if (id != null) {
      try {
        _v?.cancelVideoFrameCallback(id);
      } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
    }
  }

  void _probeInitialFrames(web.HTMLVideoElement v) {
    final pCtx = _probeCtx;
    if (pCtx == null || _probedFrames >= 2) return;
    _probedFrames++;
    try {
      pCtx.drawImage(v, 0, 0, _probeSize, _probeSize);
      final imgData = pCtx.getImageData(0, 0, _probeSize, _probeSize);
      final bytes = imgData.data.toDart;
      int firstBadBottomRow = _probeSize;

      for (int y = 40; y < _probeSize; y++) {
        int greenSlimePixels = 0;
        final rowOffset = y * _probeSize * 4;
        for (int x = 0; x < _probeSize; x++) {
          final i = rowOffset + (x << 2);
          final r = bytes[i];
          final g = bytes[i + 1];
          final b = bytes[i + 2];
          if (r <= 18 && b <= 18 && g >= 38 && g > (r + b) * 2) {
            greenSlimePixels++;
          }
        }
        if (greenSlimePixels >= (_probeSize >> 2)) {
          firstBadBottomRow = y;
          break;
        }
      }

      if (firstBadBottomRow < _probeSize) {
        final safeRow = (firstBadBottomRow - 3).clamp(40, _probeSize);
        final ratio = safeRow / _probeSize;
        if (ratio < _cleanCropRatio) {
          _cleanCropRatio = ratio;
        }
      }
      _cropCache[url] = _cleanCropRatio;
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }

    if (_probedFrames >= 2) {
      _probeCtx = null;
    }
  }

  Future<void> _grab({bool forceFirstFrame = false}) async {
    final v = _v;
    final canvas = _canvas;
    final ctx = _ctx;
    if (v == null || canvas == null || ctx == null || _busy || v.readyState < 2 || v.videoWidth == 0) return;
    if (!forceFirstFrame && (_paused || !windowFocused.value) && frame.value != null) return;
    _busy = true;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _lastGrabMs = nowMs;
    try {
      final rawW = v.videoWidth;
      final rawH = v.videoHeight;
      final cappedW = math.min(rawW, width);
      final targetW = math.max(2, cappedW & ~1);
      final scaledH = rawW > 0 ? ((rawH * targetW) ~/ rawW) : rawH;
      final targetH = math.max(2, scaledH & ~1);

      if (_probedFrames < 2) {
        _probeInitialFrames(v);
      }

      final srcH = (rawH * _cleanCropRatio).round().clamp(1, rawH);
      final srcW = (rawW * _cleanCropRatio).round().clamp(1, rawW);
      final srcX = ((rawW - srcW) >> 1);

      // Update sharp cover frame only when non-ambient listeners exist
      if (_refs > _ambientRefs || forceFirstFrame) {
        if (canvas.width != targetW || canvas.height != targetH) {
          canvas.width = targetW;
          canvas.height = targetH;
        }
        ctx.drawImage(v, srcX, 0, srcW, srcH, 0, 0, targetW, targetH);
        final img = await ui_web.createImageFromTextureSource(
          canvas,
          width: targetW,
          height: targetH,
        );
        if (_v == null) {
          img.dispose();
          return;
        }
        final old = frame.value;
        frame.value = img;
        old?.dispose();
      }

      // Update tiny 112px optical-glow ambient frame at <= 10fps when needed
      if (_ambientRefs > 0 && (ambientFrame.value == null || nowMs - _lastAmbientMs >= _minAmbientMs)) {
        _lastAmbientMs = nowMs;
        final ambW = _ambientWidth;
        final ambH = math.max(2, ((rawH * ambW) ~/ math.max(1, rawW)) & ~1);
        final ambCanvas = _ambCanvas ??= (web.document.createElement('canvas') as web.HTMLCanvasElement);
        final ambCtx = _ambCtx ??= (ambCanvas.getContext('2d') as web.CanvasRenderingContext2D?);
        if (ambCtx != null) {
          if (ambCanvas.width != ambW || ambCanvas.height != ambH) {
            ambCanvas.width = ambW;
            ambCanvas.height = ambH;
          }
          ambCtx.drawImage(v, srcX, 0, srcW, srcH, 0, 0, ambW, ambH);
          final ambImg = await ui_web.createImageFromTextureSource(
            ambCanvas,
            width: ambW,
            height: ambH,
          );
          if (_v == null) {
            ambImg.dispose();
            return;
          }
          final oldAmb = ambientFrame.value;
          ambientFrame.value = ambImg;
          oldAmb?.dispose();
        }
      }
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  void play() {
    _paused = false;
    if (windowFocused.value) {
      _startWatching();
      _v?.play().toDart.catchError((_) => null);
    }
  }

  void pause() {
    _paused = true;
    _stopWatching();
    _v?.pause();
  }

  void release({bool wantAmbient = false}) {
    if (wantAmbient && _ambientRefs > 0) _ambientRefs--;
    if (_refs > 0) _refs--;
    if (_refs <= 0) {
      _pool.remove(url);
      _destroy();
    }
  }

  void dispose() => release();

  void _destroy() {
    _stopWatching();
    final v = _v;
    _v = null;
    _canvas = null;
    _ctx = null;
    _ambCanvas = null;
    _ambCtx = null;
    _probeCtx = null;
    if (v != null) {
      v.pause();
      v.removeAttribute('src');
      v.load();
      v.remove();
    }
    frame.value?.dispose();
    frame.dispose();
    ambientFrame.value?.dispose();
    ambientFrame.dispose();
  }
}
