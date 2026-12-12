import 'dart:ui' as ui show Image;
import 'dart:ui' show ImageFilter;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../models/theme_def.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/theme_blur_cache.dart';
import '../../core/media/media_blur.dart';
import 'package:flutter/foundation.dart';

/// Renders a decoded [ui.Image] at native sharpness: fits completely without cropping when
/// aspect ratios diverge, seamlessly blending into an optical atmospheric extension fill so the
/// viewport is filled with zero stretching and zero loss of composition.
class NativeStageFrame extends StatelessWidget {
  final ui.Image image;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final bool adaptiveStageFit;

  const NativeStageFrame({
    super.key,
    required this.image,
    this.fit = BoxFit.cover,
    this.filterQuality = FilterQuality.high,
    this.adaptiveStageFit = false,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedFit = adaptiveStageFit ? BoxFit.contain : fit;
    return ColoredBox(
      color: const Color(0xFF07080B),
      child: RawImage(
        image: image,
        fit: resolvedFit,
        width: double.infinity,
        height: double.infinity,
        filterQuality: filterQuality,
      ),
    );
  }
}

/// Still poster for CoverFlow thumbs & backdrops, backed by [ThemeBlurCache] for 0ms synchronous hits.
class ThemePosterImage extends StatefulWidget {
  final WallpaperTheme theme;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final Widget? placeholder;
  final bool adaptiveStageFit;

  const ThemePosterImage({
    super.key,
    required this.theme,
    this.fit = BoxFit.cover,
    this.filterQuality = FilterQuality.high,
    this.placeholder,
    this.adaptiveStageFit = false,
  });

  @override
  State<ThemePosterImage> createState() => _ThemePosterImageState();
}

class _ThemePosterImageState extends State<ThemePosterImage> {
  @override
  void initState() {
    super.initState();
    if (widget.theme.assetPath.isNotEmpty) {
      ThemeBlurCache.instance.ensurePoster(widget.theme.assetPath);
    }
  }

  @override
  void didUpdateWidget(covariant ThemePosterImage old) {
    super.didUpdateWidget(old);
    if (old.theme.assetPath != widget.theme.assetPath && widget.theme.assetPath.isNotEmpty) {
      ThemeBlurCache.instance.ensurePoster(widget.theme.assetPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeBlurCache.instance,
      builder: (context, _) {
        final cached = ThemeBlurCache.instance.posterOf(widget.theme.assetPath);
        if (cached != null) {
          return NativeStageFrame(
            image: cached,
            fit: widget.fit,
            filterQuality: widget.filterQuality,
            adaptiveStageFit: widget.adaptiveStageFit,
          );
        }
        final resolvedFit = widget.adaptiveStageFit ? BoxFit.contain : widget.fit;
        final net = widget.theme.assetPath.startsWith('http');
        final rawChild = net
            ? Image.network(
                widget.theme.assetPath,
                fit: resolvedFit,
                width: double.infinity,
                height: double.infinity,
                gaplessPlayback: true,
                filterQuality: widget.filterQuality,
                frameBuilder: widget.placeholder == null ? null : (_, child, frame, sync) => frame == null && !sync ? widget.placeholder! : child,
                errorBuilder: (_, __, ___) =>
                    widget.placeholder ??
                    Container(
                      color: const Color(0xFF1A1B22),
                      child: const Icon(Icons.wallpaper_rounded, color: Colors.white38),
                    ),
              )
            : Image.asset(
                widget.theme.assetPath,
                fit: resolvedFit,
                width: double.infinity,
                height: double.infinity,
                gaplessPlayback: true,
                filterQuality: widget.filterQuality,
                frameBuilder: widget.placeholder == null ? null : (_, child, frame, sync) => frame == null && !sync ? widget.placeholder! : child,
                errorBuilder: (_, __, ___) =>
                    widget.placeholder ??
                    Container(
                      color: const Color(0xFF1A1B22),
                      child: const Icon(Icons.wallpaper_rounded, color: Colors.white38),
                    ),
              );
        if (!widget.adaptiveStageFit) return rawChild;
        return ColoredBox(color: const Color(0xFF07080B), child: rawChild);
      },
    );
  }
}

/// The Premium Theme Market's background, ported by Claude (2026-10-17) from David's Premium Theme Market source,
/// SimpleBackgroundVideo.tsx (the one App.tsx plays): the video behind everything with
/// `filter: blur(20px) brightness(0.5) contrast(1.2)`, opacity 0.7 (0.3 while it loads), over black,
/// under `rgba(0,0,0,0.2)`. The YouTube video it played is the theme's live wallpaper here.
class PremiumAmbient {
  PremiumAmbient._();

  /// The market's play / pause (Player.tsx) drives this; the background follows it.
  static final ValueNotifier<bool> playing = ValueNotifier(true);
}

class BuilderAmbientFilter {
  BuilderAmbientFilter._();

  static const double blurSigma = 20.0;
  static const double layerOpacity = 0.7;
  static const Color darkOverlay = Color(0x33000000); // rgba(0,0,0,0.2)

  // brightness(0.5)
  static const ColorFilter _brightness = ColorFilter.matrix(<double>[
    0.5, 0, 0, 0, 0,
    0, 0.5, 0, 0, 0,
    0, 0, 0.5, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  // contrast(1.2) — translate = 0.5 * (1 - c) * 255 = -25.5
  static const ColorFilter _contrast = ColorFilter.matrix(<double>[
    1.2, 0, 0, 0, -25.5,
    0, 1.2, 0, 0, -25.5,
    0, 0, 1.2, 0, -25.5,
    0, 0, 0, 1, 0,
  ]);

  /// Wraps a lightweight 112px [ambientFrame] with bilinear soft glow + mood tint
  /// (ZERO per-frame `ImageFilter.blur` pass).
  static Widget wrapLowResAmbient(Widget lowResChild, {bool loading = false}) {
    final tinted = ColorFiltered(
      colorFilter: _contrast,
      child: ColorFiltered(
        colorFilter: _brightness,
        child: lowResChild,
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        AnimatedOpacity(duration: const Duration(milliseconds: 350), curve: Curves.easeInOut, opacity: loading ? 0.3 : layerOpacity, child: tinted),
        const ColoredBox(color: darkOverlay),
      ],
    );
  }

  /// [child] with the source's treatment.
  static Widget wrap(Widget child, {double sigma = blurSigma, bool loading = false}) {
    final filtered = ColorFiltered(
      colorFilter: _contrast,
      child: ColorFiltered(
        colorFilter: _brightness,
        child: sigma <= 0
            ? child
            : ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp), child: child),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        AnimatedOpacity(duration: const Duration(milliseconds: 350), curve: Curves.easeInOut, opacity: loading ? 0.3 : layerOpacity, child: filtered),
        const ColoredBox(color: darkOverlay),
      ],
    );
  }
}

/// Full-bleed living wallpaper: its loop when it has one, else its poster.
/// Uses pooled [VideoPlayerController]s, pooled [LiveFrames], and [ThemeBlurCache]
/// so switching themes or opening/closing overlays never regenerates blurs or re-downloads videos.
class ThemeLivingBackdrop extends StatefulWidget {
  final WallpaperTheme theme;
  /// When false, always show poster.
  final bool preferVideo;
  /// The Premium Theme Market's background (SimpleBackgroundVideo.tsx).
  final bool builderAmbient;
  /// Host surface lifecycle override; null preserves the standalone media setting.
  final bool? freezeForSurface;

  const ThemeLivingBackdrop({
    super.key,
    required this.theme,
    this.preferVideo = true,
    this.builderAmbient = false,
    this.freezeForSurface,
  });

  @override
  State<ThemeLivingBackdrop> createState() => _ThemeLivingBackdropState();
}

/// Where the browser finds a theme's media: its own address, or the app's bundled asset.
String themeMediaUrl(String path) => path.startsWith('http') ? path : 'assets/$path';

class _ThemeLivingBackdropState extends State<ThemeLivingBackdrop> {
  static final Map<String, VideoPlayerController> _videoPool = {};
  static const int _maxVideoPool = 1;

  VideoPlayerController? _controller;
  LiveFrames? _frames;
  bool _ready = false;

  bool get _blurred => widget.freezeForSurface ?? MediaBlur.enabled.value;
  bool get _shouldPlay => !_blurred &&
      (!widget.builderAmbient || PremiumAmbient.playing.value);

  @override
  void initState() {
    super.initState();
    _boot();
    PremiumAmbient.playing.addListener(_follow);
    MediaBlur.enabled.addListener(_applyBlurState);
  }

  @override
  void didUpdateWidget(covariant ThemeLivingBackdrop old) {
    super.didUpdateWidget(old);
    if (old.theme.id != widget.theme.id ||
        old.theme.videoPath != widget.theme.videoPath ||
        old.preferVideo != widget.preferVideo ||
        old.builderAmbient != widget.builderAmbient) {
      _detachCurrent(wasAmbient: old.builderAmbient, disposePoolIfPoster: !widget.preferVideo);
      _boot();
    } else if (old.freezeForSurface != widget.freezeForSurface) {
      _applyBlurState();
    }
  }

  void _detachCurrent({required bool wasAmbient, bool disposePoolIfPoster = false}) {
    _controller?.pause();
    _controller = null;
    if (disposePoolIfPoster) {
      for (final c in _videoPool.values) {
        c.dispose();
      }
      _videoPool.clear();
    }
    _frames?.release(wantAmbient: wasAmbient);
    _frames = null;
    _ready = false;
  }

  void _follow() {
    _applyBlurState();
  }

  // Freeze the actual decoder, retaining the last frame for the optical blur.
  void _applyBlurState() {
    final f = _frames;
    if (f != null) {
      _shouldPlay ? f.play() : f.pause();
    }
    final c = _controller;
    if (c != null && c.value.isInitialized) {
      _shouldPlay ? c.play() : c.pause();
    }
    if (mounted) setState(() {});
  }

  Future<void> _boot() async {
    final path = widget.theme.videoPath;
    final hasVideo = widget.preferVideo && path != null && path.isNotEmpty;
    if (!hasVideo && widget.theme.assetPath.isNotEmpty) {
      ThemeBlurCache.instance.ensureAllPresets(widget.theme.assetPath);
    }
    if (!hasVideo) {
      if (mounted) setState(() => _ready = false);
      return;
    }
    if (widget.builderAmbient || kIsWeb) {
      _frames = LiveFrames(
        themeMediaUrl(path),
        width: 540,
        fps: widget.builderAmbient ? 18 : 20,
        wantAmbient: widget.builderAmbient,
      );
      _follow();
      if (mounted) setState(() {});
      return;
    }
    try {
      final existing = _videoPool.remove(path);
      if (existing != null && existing.value.isInitialized) {
        _videoPool[path] = existing;
        _controller = existing;
        _ready = true;
        _applyBlurState();
        if (mounted) setState(() {});
        return;
      }
      if (_videoPool.length >= _maxVideoPool) {
        final oldestKey = _videoPool.keys.first;
        _videoPool.remove(oldestKey)?.dispose();
      }
      final c = path.startsWith('http') ? VideoPlayerController.networkUrl(Uri.parse(path)) : VideoPlayerController.asset(path);
      _controller = c;
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      if (!mounted || _controller != c) {
        await c.dispose();
        return;
      }
      if (_shouldPlay) {
        await c.play();
      } else {
        await c.pause();
      }
      _videoPool[path] = c;
      if (mounted && _controller == c) setState(() => _ready = true);
    } catch (e) {
      debugPrint('ThemeLivingBackdrop video fallback: $e');
      _controller = null;
    }
  }

  @override
  void dispose() {
    PremiumAmbient.playing.removeListener(_follow);
    MediaBlur.enabled.removeListener(_applyBlurState);
    _detachCurrent(wasAmbient: widget.builderAmbient, disposePoolIfPoster: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.theme.videoPath;
    final hasVideo = widget.preferVideo && path != null && path.isNotEmpty;
    if (widget.builderAmbient) {
      final f = _frames;
      if (f != null) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ValueListenableBuilder<ui.Image?>(
              valueListenable: f.ambientFrame,
              builder: (_, img, __) {
                if (img != null) {
                  return RepaintBoundary(
                    child: BuilderAmbientFilter.wrapLowResAmbient(
                      RawImage(
                        image: img,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        filterQuality: FilterQuality.low,
                      ),
                    ),
                  );
                }
                return const ColoredBox(color: Color(0xFF05070C));
              },
            ),
            const IgnorePointer(child: ColoredBox(color: Color(0x78030508))),
          ],
        );
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedThemeSurface(
            assetPath: widget.theme.assetPath,
            preset: ThemeBlurPreset.ambient,
            placeholder: const ColoredBox(color: Colors.black),
          ),
          const IgnorePointer(child: ColoredBox(color: Color(0x78030508))),
        ],
      );
    }
    final f = _frames;
    if (kIsWeb && hasVideo && f != null) {
      return ValueListenableBuilder<ui.Image?>(
        valueListenable: f.frame,
        builder: (_, img, __) {
          if (img == null) return const ColoredBox(color: Color(0xFF05070C));
          final stage = NativeStageFrame(
            image: img,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
            adaptiveStageFit: false,
          );
          // Blur is a switch, not a layer: the frames are paused, so this is one
          // blur pass over a still snapshot and nothing keeps decoding.
          if (!_blurred) return stage;
          return RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
              child: stage,
            ),
          );
        },
      );
    }
    final c = _controller;
    if (_ready && c != null && c.value.isInitialized) {
      final Widget vid = FittedBox(
        fit: BoxFit.fill,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
      );
      if (!_blurred) return vid;
      return RepaintBoundary(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
          child: vid,
        ),
      );
    }
    final poster = ThemePosterImage(theme: widget.theme, fit: BoxFit.fill, filterQuality: FilterQuality.high, adaptiveStageFit: false);
    if (!_blurred) return poster;
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
      child: poster,
    );
  }
}

/// Cover media: poster by default; optional center video when [playVideo] and web-safe.
class ThemeCoverMedia extends StatelessWidget {
  final WallpaperTheme theme;
  final bool playVideo;

  const ThemeCoverMedia({
    super.key,
    required this.theme,
    this.playVideo = false,
  });

  @override
  Widget build(BuildContext context) {
    final useVideo = playVideo &&
        theme.videoPath != null &&
        !kIsWeb;
    if (useVideo) {
      return ThemeLivingBackdrop(
        key: ValueKey('cover-vid-${theme.id}'),
        theme: theme,
        preferVideo: true,
      );
    }
    return ThemePosterImage(theme: theme);
  }
}
