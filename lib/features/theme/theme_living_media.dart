import 'dart:ui' as ui show Image;
import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../models/theme_def.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/theme_blur_cache.dart';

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
    if (!adaptiveStageFit || fit != BoxFit.cover) {
      return RawImage(
        image: image,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        filterQuality: filterQuality,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final vw = box.maxWidth;
        final vh = box.maxHeight;
        final iw = image.width.toDouble();
        final ih = image.height.toDouble();
        if (vw <= 0 || vh <= 0 || iw <= 0 || ih <= 0) {
          return RawImage(
            image: image,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            filterQuality: filterQuality,
          );
        }
        final vAspect = vw / vh;
        final iAspect = iw / ih;
        final ratioDiff = (vAspect - iAspect).abs() / iAspect;
        if (ratioDiff < 0.08) {
          return RawImage(
            image: image,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            filterQuality: filterQuality,
          );
        }
        final horizontalBars = vAspect > iAspect;
        return Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.clamp),
              child: RawImage(
                image: image,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.medium,
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => LinearGradient(
                begin: horizontalBars ? Alignment.centerLeft : Alignment.topCenter,
                end: horizontalBars ? Alignment.centerRight : Alignment.bottomCenter,
                colors: const [
                  Color(0x00FFFFFF),
                  Color(0xFFFFFFFF),
                  Color(0xFFFFFFFF),
                  Color(0x00FFFFFF),
                ],
                stops: const [0.0, 0.06, 0.94, 1.0],
              ).createShader(rect),
              child: RawImage(
                image: image,
                fit: BoxFit.contain,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.high,
              ),
            ),
          ],
        );
      },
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
        return Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.clamp),
              child: net
                  ? Image.network(widget.theme.assetPath, fit: BoxFit.cover, width: double.infinity, height: double.infinity, filterQuality: FilterQuality.low, errorBuilder: (_, __, ___) => const SizedBox.shrink())
                  : Image.asset(widget.theme.assetPath, fit: BoxFit.cover, width: double.infinity, height: double.infinity, filterQuality: FilterQuality.low, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
            rawChild,
          ],
        );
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

  const ThemeLivingBackdrop({
    super.key,
    required this.theme,
    this.preferVideo = true,
    this.builderAmbient = false,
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

  @override
  void initState() {
    super.initState();
    _boot();
    PremiumAmbient.playing.addListener(_follow);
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
    final f = _frames;
    if (f == null) return;
    PremiumAmbient.playing.value ? f.play() : f.pause();
  }

  Future<void> _boot() async {
    if (widget.theme.assetPath.isNotEmpty) {
      ThemeBlurCache.instance.ensureAllPresets(widget.theme.assetPath);
    }
    final path = widget.theme.videoPath;
    if (!widget.preferVideo || path == null || path.isEmpty) {
      if (mounted) setState(() => _ready = false);
      return;
    }
    if (widget.builderAmbient) {
      _frames = LiveFrames(themeMediaUrl(path), width: 540, fps: 18, wantAmbient: true);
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
        existing.play();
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
      await c.play();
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
    _detachCurrent(wasAmbient: widget.builderAmbient, disposePoolIfPoster: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.builderAmbient) {
      final posterFallback = CachedThemeSurface(
        assetPath: widget.theme.assetPath,
        preset: ThemeBlurPreset.ambient,
        placeholder: const ColoredBox(color: Colors.black),
      );
      final f = _frames;
      if (f == null) return posterFallback;
      return ValueListenableBuilder<ui.Image?>(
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
          return posterFallback;
        },
      );
    }
    final f = _frames;
    if (kIsWeb && f != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ThemePosterImage(
            theme: widget.theme,
            filterQuality: FilterQuality.high,
            adaptiveStageFit: true,
          ),
          ValueListenableBuilder<ui.Image?>(
            valueListenable: f.frame,
            builder: (_, img, __) {
              if (img == null) return const SizedBox.shrink();
              return NativeStageFrame(
                image: img,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                adaptiveStageFit: true,
              );
            },
          ),
        ],
      );
    }
    final c = _controller;
    if (_ready && c != null && c.value.isInitialized) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ThemePosterImage(theme: widget.theme, filterQuality: FilterQuality.high, adaptiveStageFit: true),
          FittedBox(
            fit: BoxFit.contain,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
          ),
        ],
      );
    }
    return ThemePosterImage(theme: widget.theme, filterQuality: FilterQuality.high, adaptiveStageFit: true);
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
