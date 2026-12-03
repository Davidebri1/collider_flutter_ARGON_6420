import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../vision/vision_kit.dart';

/// Collider's own video player. Made by Claude (2026-10-18) from David's Figma reference row 19 (417:8630,
/// visionOS video player), revised the same day on his notes:
///  - proportions are the reference's: the window takes about 60% of the space it sits in (the reference: 590 of
///    960 across), the control bar about 57% of the window's width, and the bar rides over the window's lower edge
///    as a visionOS ornament does;
///  - nothing is laid over the picture: close, back and forward, play/pause, the position line, volume and more all
///    sit in the one bar under it ("the obvious thing is to include all those buttons in the ... progress bar");
///  - volume is a button; its slider shows only while it is being changed, then folds away;
///  - "more" holds the [actions] as icons.
/// The window rises into place when summoned; the bar fades after a few seconds of stillness and returns on a touch
/// or a move.
class VideoWindow extends StatefulWidget {
  final String url;
  final String? poster;
  final String title;
  final VoidCallback onClose;
  final List<Widget> actions;
  final bool active;

  const VideoWindow({
    super.key,
    required this.url,
    this.poster,
    this.title = 'Spatial Playback',
    required this.onClose,
    this.actions = const [],
    this.active = true,
  });

  @override
  State<VideoWindow> createState() => _VideoWindowState();
}

class _VideoWindowState extends State<VideoWindow> with SingleTickerProviderStateMixin {
  static const _share = 0.72;
  static const _barShare = 0.88;
  static const _barH = 74.0;

  VideoPlayerController? _c;
  double _volume = 0; // starts silent, as a looping wallpaper should
  bool _more = false;
  bool _chrome = true;
  bool _volumeOpen = false;
  Timer? _volumeFold;
  DateTime _lastTouch = DateTime.now();
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))..forward();

  @override
  void initState() {
    super.initState();
    if (widget.active) _start();
  }

  @override
  void didUpdateWidget(VideoWindow old) {
    super.didUpdateWidget(old);
    if (widget.active && _c == null) _start();
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (!widget.active && c.value.isPlaying) c.pause();
    if (widget.active && !old.active) c.play();
  }

  void _start() {
    final c = _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    c.addListener(_tick);
    c.initialize().then((_) async {
      await c.setLooping(true);
      await c.setVolume(_volume);
      if (widget.active) await c.play();
    });
  }

  void _tick() {
    if (!mounted) return;
    final still = DateTime.now().difference(_lastTouch).inMilliseconds > 3200;
    final playing = _c?.value.isPlaying ?? false;
    setState(() => _chrome = !(still && playing && !_more && !_volumeOpen));
  }

  void _touch() {
    _lastTouch = DateTime.now();
    if (!_chrome) setState(() => _chrome = true);
  }

  @override
  void dispose() {
    _volumeFold?.cancel();
    _c?.removeListener(_tick);
    _c?.dispose();
    _in.dispose();
    super.dispose();
  }

  void _skip(int s) {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    final d = c.value.duration;
    var p = c.value.position + Duration(seconds: s);
    if (p < Duration.zero) p = Duration.zero;
    if (p > d) p = d;
    c.seekTo(p);
    _touch();
  }

  void _seek(double dx, double w) {
    final c = _c;
    if (c == null || w <= 0 || !c.value.isInitialized) return;
    c.seekTo(c.value.duration * (dx / w).clamp(0.0, 1.0));
    _touch();
  }

  /// The slider shows while the volume is being changed and folds away 1.6 s after the last change.
  void _setVolume(double x) {
    setState(() {
      _volume = x;
      _volumeOpen = true;
    });
    _c?.setVolume(x);
    _touch();
    _volumeFold?.cancel();
    _volumeFold = Timer(const Duration(milliseconds: 1600), () => mounted ? setState(() => _volumeOpen = false) : null);
  }

  String _fmt(Duration d) {
    final s = d.inSeconds;
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final rem = (s % 60).toString().padLeft(2, '0');
    return '$m:$rem';
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final v = c?.value;
    final ready = v != null && v.isInitialized;
    final ar = ready && v.aspectRatio > 0 ? v.aspectRatio : 16 / 9;
    final dur = ready ? v.duration : Duration.zero;
    final pos = ready ? v.position : Duration.zero;
    final d = dur.inMilliseconds;
    final f = d == 0 ? 0.0 : (pos.inMilliseconds / d).clamp(0.0, 1.0);
    final rise = CurvedAnimation(parent: _in, curve: const Cubic(0.2, 0.9, 0.25, 1));
    return MouseRegion(
      onHover: (_) => _touch(),
      child: AnimatedBuilder(
        animation: rise,
        builder: (_, child) => Opacity(
          opacity: rise.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 28 * (1 - rise.value)),
            child: Transform.scale(scale: 0.94 + 0.06 * rise.value, child: child),
          ),
        ),
        child: LayoutBuilder(builder: (context, box) {
          var picW = (box.maxWidth * _share).clamp(290.0, box.maxWidth - 28.0);
          var picH = picW / ar;
          final maxH = box.maxHeight * 0.68;
          if (picH > maxH) {
            picH = maxH;
            picW = picH * ar;
          }
          final barW = (picW * _barShare).clamp(284.0, box.maxWidth - 36.0);
          return Center(
            child: GestureDetector(
              onTap: _touch,
              child: SizedBox(
                width: picW > barW ? picW : barW,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Picture window
                    Container(
                      width: picW,
                      height: picH,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 42, offset: Offset(0, 18))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ready
                                ? FittedBox(fit: BoxFit.cover, child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(c!)))
                                : (widget.poster != null && widget.poster!.isNotEmpty
                                    ? Image.asset(widget.poster!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black))
                                    : const ColoredBox(color: Colors.black)),
                            // Top-right close glyph
                            Positioned(
                              top: 10,
                              right: 10,
                              child: AnimatedOpacity(
                                opacity: _chrome ? 1 : 0,
                                duration: const Duration(milliseconds: 300),
                                child: VPress(
                                  onTap: widget.onClose,
                                  tooltip: 'Close',
                                  child: const SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: Center(
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 19,
                                        color: Colors.white,
                                        shadows: [Shadow(color: Color(0xCC000000), blurRadius: 8)],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Figma 417-8630 frosted floating Spatial Video Player control capsule
                    Transform.translate(
                      offset: const Offset(0, -_barH * 0.34),
                      child: AnimatedOpacity(
                        opacity: _chrome ? 1 : 0,
                        duration: const Duration(milliseconds: 380),
                        curve: Curves.easeOut,
                        child: IgnorePointer(
                          ignoring: !_chrome,
                          child: SizedBox(
                            width: barW,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                VGlass(
                                  material: VMaterial.elevated,
                                  radius: 24,
                                  padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Row 1: Timestamps + Blue Scrubber Track
                                      Row(
                                        children: [
                                          Text(
                                            _fmt(pos),
                                            style: VType.geist(10.0, weight: FontWeight.w500, color: const Color(0xCCFFFFFF)),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: LayoutBuilder(
                                              builder: (_, b) => GestureDetector(
                                                behavior: HitTestBehavior.opaque,
                                                onTapDown: (e) => _seek(e.localPosition.dx, b.maxWidth),
                                                onHorizontalDragUpdate: (e) => _seek(e.localPosition.dx, b.maxWidth),
                                                child: SizedBox(height: 18, child: Center(child: _Line(value: f))),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _fmt(dur),
                                            style: VType.geist(10.0, weight: FontWeight.w500, color: const Color(0x8FFFFFFF)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      // Row 2: Transport + White Play/Pause Orb + Title + Spatial Badge + Volume + Fullscreen/Close
                                      Row(
                                        children: [
                                          _Plain(icon: Icons.skip_previous_rounded, size: 17, onTap: () => _skip(-10)),
                                          const SizedBox(width: 4),
                                          VPress(
                                            onTap: () {
                                              if (!ready) return;
                                              v.isPlaying ? c!.pause() : c!.play();
                                              _touch();
                                            },
                                            tooltip: ready && v.isPlaying ? 'Pause' : 'Play',
                                            child: Container(
                                              width: 28,
                                              height: 28,
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                                boxShadow: [BoxShadow(color: Color(0x55FFFFFF), blurRadius: 10)],
                                              ),
                                              child: Icon(
                                                ready && v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                                size: 18,
                                                color: const Color(0xFF0A0A0E),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          _Plain(icon: Icons.skip_next_rounded, size: 17, onTap: () => _skip(10)),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              widget.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: VType.geist(10.8, weight: FontWeight.w600, color: Colors.white),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0x1EFFFFFF),
                                              borderRadius: BorderRadius.circular(VRadius.full),
                                              border: Border.all(color: const Color(0x28FFFFFF), width: 0.6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.graphic_eq_rounded, size: 10.5, color: Color(0xCCFFFFFF)),
                                                const SizedBox(width: 3),
                                                Text(
                                                  'Spatial',
                                                  style: VType.geist(9.0, weight: FontWeight.w600, color: const Color(0xE6FFFFFF)),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          _Plain(
                                            icon: _volume > 0 ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                                            size: 16,
                                            onTap: () => _setVolume(_volume > 0 ? 0 : 0.8),
                                          ),
                                          _Plain(
                                            icon: Icons.fullscreen_exit_rounded,
                                            size: 16,
                                            onTap: widget.onClose,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                AnimatedSize(
                                  duration: VMotion.base,
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _volumeOpen || (_more && widget.actions.isNotEmpty)
                                      ? Padding(
                                          padding: const EdgeInsets.only(top: 8),
                                          child: Align(
                                            alignment: Alignment.centerRight,
                                            child: VGlass(
                                              material: VMaterial.elevated,
                                              radius: VRadius.full,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              child: _volumeOpen
                                                  ? SizedBox(
                                                      width: 140,
                                                      height: 28,
                                                      child: LayoutBuilder(
                                                        builder: (_, b) => GestureDetector(
                                                          behavior: HitTestBehavior.opaque,
                                                          onTapDown: (e) => _setVolume((e.localPosition.dx / b.maxWidth).clamp(0.0, 1.0)),
                                                          onHorizontalDragUpdate: (e) => _setVolume((e.localPosition.dx / b.maxWidth).clamp(0.0, 1.0)),
                                                          child: Center(child: _Line(value: _volume)),
                                                        ),
                                                      ),
                                                    )
                                                  : Row(mainAxisSize: MainAxisSize.min, children: widget.actions),
                                            ),
                                          ),
                                        )
                                      : const SizedBox(width: double.infinity),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final double value;
  const _Line({required this.value});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(VRadius.full),
        child: SizedBox(
          height: 4,
          width: double.infinity,
          child: Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Color(0x36FFFFFF))),
            FractionallySizedBox(
              widthFactor: value,
              heightFactor: 1,
              alignment: Alignment.centerLeft,
              child: const ColoredBox(color: Color(0xFF0A84FF)),
            ),
          ]),
        ),
      );
}

/// A control in the bar: crisp glyph with generous hit target.
class _Plain extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  const _Plain({required this.icon, required this.onTap, this.size = 18});

  @override
  Widget build(BuildContext context) => VPress(
        onTap: onTap,
        child: SizedBox(width: 28, height: 28, child: Icon(icon, size: size, color: const Color(0xE6FFFFFF))),
      );
}

