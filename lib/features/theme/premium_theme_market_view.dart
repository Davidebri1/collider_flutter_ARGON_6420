import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/audio/music_player.dart';
import '../../core/drafts.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/theme_blur_cache.dart';
import '../../core/media/theme_cloud.dart';
import '../../core/vision/vision_kit.dart';
import '../../models/theme_def.dart';
import 'theme_living_media.dart';
import 'theme_pack_store.dart';

/// Premium Theme Market — Pure 41923 9:16 CoverFlow showcase with lightweight
/// static poster floor reflections, pure typographic track preview wheel,
/// clean top search, and GPU-budgeted live center cover playback.
class PremiumThemeMarketView extends StatefulWidget {
  final WallpaperTheme currentTheme;
  final ValueChanged<WallpaperTheme> onApplyTheme;
  final ValueChanged<WallpaperTheme> onPreviewTheme;
  final VoidCallback onClose;
  final bool active;

  const PremiumThemeMarketView({
    super.key,
    required this.currentTheme,
    required this.onApplyTheme,
    required this.onPreviewTheme,
    required this.onClose,
    this.active = true,
  });

  @override
  State<PremiumThemeMarketView> createState() => _PremiumThemeMarketViewState();
}

class _PremiumThemeMarketViewState extends State<PremiumThemeMarketView> with SingleTickerProviderStateMixin {
  String _query = '';
  List<WallpaperTheme> _shown = const [];
  int _index = 0;

  bool _dragging = false;
  double _dragStart = 0, _dragOffset = 0, _velocity = 0;
  int _lastDragTime = 0;
  late final AnimationController _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  final ValueNotifier<double> _dragN = ValueNotifier(0);
  double _from = 0, _to = 0;
  final FocusNode _keys = FocusNode();
  final Map<int, LiveFrames> _live = {};
  int _track = 0;
  bool _buying = false;

  static const _ease = Cubic(0.23, 1, 0.32, 1);

  WallpaperTheme? get _selected => _shown.isEmpty ? null : _at(_index);
  WallpaperTheme _at(int i) => _shown[((i % _shown.length) + _shown.length) % _shown.length];
  double get _pos => _from + (_to - _from) * _ease.transform(_move.value);

  @override
  void initState() {
    super.initState();
    PremiumAmbient.playing.value = true;
    ThemeCloud.instance.addListener(_reload);
    ThemeCloud.instance.init();
    ThemePackStore.instance.addListener(_storeChanged);
    ThemePackStore.instance.init();
    _move.addStatusListener(_onMoveStatus);
    _reload();
    _keys.requestFocus();
  }

  @override
  void didUpdateWidget(covariant PremiumThemeMarketView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      if (!widget.active) {
        _dropFrames(all: true);
      } else {
        setState(() {});
      }
    }
  }

  void _onMoveStatus(AnimationStatus s) {
    if (!mounted) return;
    final current = _live[_index];
    if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) {
      if (!_dragging && widget.active && PremiumAmbient.playing.value) {
        current?.play();
      }
    } else if (s == AnimationStatus.forward) {
      current?.pause();
    }
  }

  @override
  void dispose() {
    _move.removeStatusListener(_onMoveStatus);
    ThemeCloud.instance.removeListener(_reload);
    ThemePackStore.instance.removeListener(_storeChanged);
    _search?.cancel();
    _move.dispose();
    _dragN.dispose();
    _keys.dispose();
    for (final f in _live.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  Widget _empty() {
    if (!ThemeCloud.instance.failed) {
      return const Center(
        child: CupertinoActivityIndicator(radius: 14, color: Color(0xFF9CA3AF)),
      );
    }
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('The wallpapers could not be loaded.', textAlign: TextAlign.center, style: VType.callout(color: VColors.textSecondary)),
        const SizedBox(height: 14),
        VPress(
          onTap: () => ThemeCloud.instance.reload(),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(999)),
            child: Center(child: Text('Try again', style: VType.callout(color: Colors.white, weight: FontWeight.w600))),
          ),
        ),
      ]),
    );
  }

  void _reload() {
    final rawAll = WallpaperCatalog.premiumThemes;
    final seenNames = <String>{};
    final all = <WallpaperTheme>[
      for (final t in rawAll)
        if (seenNames.add(t.name.toLowerCase().trim())) t,
    ];
    ThemePackStore.instance.loadPrices(all);
    final q = _query.trim().toLowerCase();
    var found = q.isEmpty ? all : all.where((t) => t.name.toLowerCase().contains(q) || t.id.contains(q)).toList();
    if (found.isEmpty) found = all;
    final keep = _selected?.id;
    setState(() {
      _shown = found;
      final i = keep == null ? -1 : found.indexWhere((t) => t.id == keep);
      _index = i >= 0 ? i : found.length ~/ 2;
      _from = _to = _index.toDouble();
      _dropFrames();
    });
    final s = _selected;
    if (s != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onPreviewTheme(s));
    }
  }

  Timer? _search;

  void _onSearch(String v) {
    _search?.cancel();
    if (v.trim().isEmpty) {
      _query = '';
      _reload();
      return;
    }
    _search = Timer(const Duration(milliseconds: 300), () {
      _query = v;
      _reload();
    });
  }

  void _clearSearch() {
    _search?.cancel();
    _query = '';
    _reload();
  }

  void _select(int i) {
    if (_shown.isEmpty || (i == _index && !_dragging)) return;
    final n = _shown.length;
    var startPos = _pos + (_dragging ? -_dragOffset / 108.0 : 0.0);
    if (n > 1) {
      startPos += n * ((i.toDouble() - startPos) / n).roundToDouble();
    }
    _from = startPos;
    _to = i.toDouble();
    final moved = i != _index;
    _index = i;
    _move.forward(from: 0);
    if (!moved) return;
    _track = 0;
    _dropFrames();
    final t = _selected!;
    ThemeBlurCache.instance.setActiveTheme(t);
    ThemeBlurCache.instance.prewarmThemes([_at(i - 1), t, _at(i + 1)]);
    widget.onPreviewTheme(t);
    if (PremiumAmbient.playing.value) _playSong(t);
    if (mounted) setState(() {});
  }

  void _dragStartAt(double x) {
    _dragging = true;
    _dragStart = x;
    _dragOffset = 0;
    _dragN.value = 0;
    _velocity = 0;
    _lastDragTime = DateTime.now().millisecondsSinceEpoch;
    _live[_index]?.pause();
  }

  void _dragMoveTo(double x) {
    if (!_dragging) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = math.max(now - _lastDragTime, 1);
    final offset = x - _dragStart;
    _velocity = (offset - _dragOffset) / dt;
    _dragOffset = offset;
    _dragN.value = offset;
    _lastDragTime = now;
  }

  void _dragEnd() {
    if (!_dragging) return;
    const threshold = 50.0, velocityThreshold = 0.5, highVelocityThreshold = 2.0;
    var target = _index;
    final distance = _dragOffset.abs(), speed = _velocity.abs();
    if (distance > threshold || speed > velocityThreshold) {
      var jump = 1;
      if (speed > highVelocityThreshold) jump = math.min(2, (speed / 1.5).ceil());
      if (distance > threshold * 2) jump = math.max(jump, (distance / (threshold * 1.5)).floor());
      if (_dragOffset < 0 || _velocity < -velocityThreshold) {
        target = _index + jump;
      } else if (_dragOffset > 0 || _velocity > velocityThreshold) {
        target = _index - jump;
      }
    }
    _select(target);
    _dragging = false;
    _dragOffset = 0;
    _dragN.value = 0;
    _velocity = 0;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _select(_index - 1);
    } else if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
      _select(_index + 1);
    } else if (e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _playSong(WallpaperTheme t) {
    final p = MusicPlayer.instance;
    if (t.tracks.isEmpty) {
      if (p.playing) p.toggle();
      return;
    }
    final i = _track.clamp(0, t.tracks.length - 1);
    if (p.queueId == t.id && p.index == i && p.playing) return;
    p.play(i, list: MusicPlayer.forTheme(t), id: t.id);
  }

  void _focusTrack(WallpaperTheme t, int i) {
    setState(() => _track = i);
    PremiumAmbient.playing.value = true;
    _playSong(t);
  }

  ValueNotifier<ui.Image?>? _framesFor(int i, WallpaperTheme t) {
    if (!widget.active || i != _index || t.videoPath == null) return null;
    final lf = (_live[i] ??= LiveFrames(themeMediaUrl(t.videoPath!), width: 420, fps: 20));
    if (_dragging || _move.isAnimating) {
      lf.pause();
    } else if (PremiumAmbient.playing.value) {
      lf.play();
    }
    return lf.frame;
  }

  void _dropFrames({bool all = false}) {
    final gone = all ? _live.keys.toList() : _live.keys.where((k) => k != _index).toList();
    for (final k in gone) {
      _live.remove(k)?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width < 768;
    final t = _selected;
    return Focus(
      focusNode: _keys,
      onKeyEvent: _onKey,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onClose)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: size.height / 2,
            child: IgnorePointer(
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateX(60 * math.pi / 180),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0x05FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: _SearchBar(onSearch: _onSearch, onClear: _clearSearch)),
                      const SizedBox(width: 8),
                      VCircleButton(
                        icon: Icons.close_rounded,
                        size: 32,
                        tooltip: 'Close',
                        floating: true,
                        onTap: widget.onClose,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _shown.isEmpty
                      ? _empty()
                      : LayoutBuilder(
                          builder: (context, box) {
                            final availH = box.maxHeight;
                            final compactH = availH < 680;
                            final coverH = (availH * 0.44).clamp(184.0, isMobile ? 256.0 : 320.0);
                            return Center(
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(16, 4, 16, isMobile ? 74 : 40),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _coverFlow(isMobile, size.width, coverH: coverH, compactH: compactH),
                                    if (t != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        t.name,
                                        textAlign: TextAlign.center,
                                        style: VType.title2(color: Colors.white).copyWith(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2))],
                                        ),
                                      ),
                                      if (t.tracks.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        _tracks(t, compactH: compactH),
                                      ],
                                      const SizedBox(height: 10),
                                      Center(child: _apply(t)),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverFlow(bool isMobile, double width, {double coverH = 320, bool compactH = false}) {
    final cardW = isMobile ? 128.0 : (compactH ? 152.0 : 168.0);
    final cardH = isMobile ? 204.0 : (compactH ? 236.0 : 260.0);
    final spacing = isMobile ? 104.0 : 146.0;
    return SizedBox(
      height: coverH,
      width: double.infinity,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => _dragStartAt(d.globalPosition.dx),
        onHorizontalDragUpdate: (d) => _dragMoveTo(d.globalPosition.dx),
        onHorizontalDragEnd: (_) => _dragEnd(),
        onHorizontalDragCancel: _dragEnd,
        child: AnimatedBuilder(
          animation: Listenable.merge([_move, _dragN]),
          builder: (context, _) {
            final drag = _dragging ? _dragOffset / spacing : 0.0;
            final pos = _pos - drag;
            final centerSlot = pos.round();
            final reach = math.min(3, math.max(1, (_shown.length - 1) ~/ 2));
            final order = [
              for (int k = -reach; k <= reach; k++)
                if (((centerSlot + k) - pos).abs() <= 3.6) centerSlot + k
            ]..sort((a, b) {
                final da = (a - pos).abs();
                final db = (b - pos).abs();
                final cmp = db.compareTo(da);
                return cmp != 0 ? cmp : a.compareTo(b);
              });
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..setEntry(3, 2, -1 / 1500),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  for (final i in order) _cover(i, i - pos, cardW, cardH, spacing),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  double _conveyorOpacity(double a) {
    if (a <= 2.2) return 1.0;
    if (a <= 3.0) return 0.85;
    return math.max(0.0, 0.85 * (1.0 - (a - 3.0)));
  }

  Widget _cover(int i, double offset, double cardW, double cardH, double spacing) {
    final t = _at(i);
    final a = offset.abs();
    final sign = offset < 0 ? -1.0 : 1.0;
    final sideScale = math.max(0.78, 1.04 - a * 0.06);
    final s = a < 1.0 ? 1.16 + (sideScale - 1.16) * a : sideScale;
    final tx = offset * spacing;
    final tz = -140.0 * math.min(a, 1.0) - 45.0 * math.max(0.0, a - 1.0);
    final ryDeg = -sign * 52.0 * math.min(a, 1.0);
    final m = Matrix4.identity()
      ..translateByDouble(tx, 0.0, tz, 1.0)
      ..rotateY(ryDeg * math.pi / 180.0)
      ..scaleByDouble(s, s, 1.0, 1.0);
    final opacity = _conveyorOpacity(a);
    final isCurrent = i == _index;
    final showReflection = a <= 1.5;
    final frames = _framesFor(i, t);
    Widget picture() => frames == null
        ? _Poster(theme: t)
        : ValueListenableBuilder<ui.Image?>(
            valueListenable: frames,
            builder: (_, img, __) => img == null
                ? _Poster(theme: t)
                : NativeStageFrame(image: img, fit: BoxFit.cover, filterQuality: FilterQuality.medium, adaptiveStageFit: true),
          );
    return Transform(
      alignment: Alignment.center,
      transform: m,
      child: Opacity(
        opacity: opacity,
        child: GestureDetector(
          onTap: () => _select(i),
          child: SizedBox(
            width: cardW,
            height: cardH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: isCurrent
                            ? const [
                                BoxShadow(color: Color(0xCC000000), blurRadius: 28, spreadRadius: -6, offset: Offset(0, 16)),
                              ]
                            : const [
                                BoxShadow(color: Color(0x99000000), blurRadius: 16, offset: Offset(0, 8)),
                              ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(fit: StackFit.expand, children: [
                          picture(),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0x18FFFFFF), Color(0x06FFFFFF), Color(0x00FFFFFF), Color(0x18000000)],
                                stops: [0, 0.3, 0.65, 1],
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: isCurrent ? 0.38 : 0.14),
                          width: isCurrent ? 1.2 : 0.75,
                        ),
                      ),
                    ),
                  ),
                ),
                if (showReflection)
                  Positioned(
                    top: cardH + 2,
                    left: 0,
                    width: cardW,
                    height: cardH * 0.28,
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: Opacity(
                          opacity: isCurrent ? 0.32 : 0.16,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.diagonal3Values(1, -1, 1),
                                  child: _Poster(theme: t),
                                ),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0x22000000), Color(0xCC000000), Color(0xFF000000)],
                                      stops: [0.0, 0.55, 1.0],
                                    ),
                                  ),
                                ),
                              ],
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
      ),
    );
  }

  Widget _tracks(WallpaperTheme t, {bool compactH = false}) {
    final p = MusicPlayer.instance;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: AnimatedBuilder(
        key: ValueKey(t.id),
        animation: p,
        builder: (_, __) {
          final mine = p.queueId == t.id && p.index != null;
          return _TrackWheel(
            tracks: t.tracks,
            selected: (mine ? p.index! : _track).clamp(0, t.tracks.length - 1),
            onSelect: (i) => _focusTrack(t, i),
            compactH: compactH,
          );
        },
      ),
    );
  }

  Widget _apply(WallpaperTheme t) {
    final store = ThemePackStore.instance;
    final price = store.priceFor(t);
    final isLocked = price != null && !store.isUnlocked(t.id);

    if (isLocked) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VPress(
            onTap: () {
              widget.onPreviewTheme(t);
              widget.onApplyTheme(t);
            },
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: VColors.accentBlue,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x66FFFFFF), width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                  const SizedBox(width: 5),
                  Text('Set Wallpaper', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          VPress(
            onTap: () async {
              if (_buying) return;
              setState(() => _buying = true);
              final outcome = await store.buy(t);
              if (!mounted) return;
              setState(() => _buying = false);
              await PurchaseNotice.show(context, outcome, bypassed: store.bypass);
              if (outcome == PurchaseOutcome.purchased && mounted) widget.onApplyTheme(t);
            },
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: VColors.glassElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x4DFFFFFF), width: 0.8),
              ),
              child: Center(
                widthFactor: 1,
                child: _buying
                    ? const CupertinoActivityIndicator(color: Colors.white, radius: 8)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 5),
                          Text('Unlock $price', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
                        ],
                      ),
              ),
            ),
          ),
        ],
      );
    }
    return VPress(
      onTap: () => widget.onApplyTheme(t),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: VColors.accentBlue,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_rounded, size: 17, color: Colors.white),
            const SizedBox(width: 6),
            Text('Apply Theme', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Pure cinematic 41923 track wheel: centered typography on a vertical wheel with
/// smooth scale/opacity falloff and outer edge dissolve. Zero checkmarks, zero
/// equalizer clutter, zero per-row live ImageFilter blur shaders.
class _TrackWheel extends StatefulWidget {
  final List<AmbientTrack> tracks;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool compactH;
  const _TrackWheel({
    required this.tracks,
    required this.selected,
    required this.onSelect,
    this.compactH = false,
  });

  @override
  State<_TrackWheel> createState() => _TrackWheelState();
}

class _TrackWheelState extends State<_TrackWheel> with SingleTickerProviderStateMixin {
  double get _rowH => widget.compactH ? 25.0 : 30.0;
  int get _rows => widget.compactH ? 3 : 5;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  final ValueNotifier<double> _dragN = ValueNotifier(0);
  double _from = 0, _to = 0, _drag = 0;
  bool _dragging = false;

  int get _n => widget.tracks.length;
  double get _pos => _dragging ? _to - _drag / _rowH : _from + (_to - _from) * Curves.easeOutCubic.transform(_c.value);
  int _wrap(int i) => ((i % _n) + _n) % _n;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.selected.toDouble();
  }

  @override
  void didUpdateWidget(_TrackWheel old) {
    super.didUpdateWidget(old);
    final at = _to.round();
    if (_wrap(at) != widget.selected && !_dragging) {
      final k = ((at - widget.selected) / _n).round();
      _glide(widget.selected + k * _n);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _dragN.dispose();
    super.dispose();
  }

  void _glide(int i) {
    _from = _pos;
    _to = i.toDouble();
    _c.forward(from: 0);
  }

  void _choose(int i) {
    _glide(i);
    if (_wrap(i) != widget.selected) widget.onSelect(_wrap(i));
  }

  @override
  Widget build(BuildContext context) {
    final base = VType.callout(color: Colors.white, weight: FontWeight.w500).copyWith(fontSize: widget.compactH ? 13 : 14.5, height: 1.2);
    final halfRows = (_rows - 1) ~/ 2 + 1;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) {
        _to = _pos;
        _drag = 0;
        _dragging = true;
        _c.stop();
        _dragN.value = 0;
      },
      onVerticalDragUpdate: (d) {
        _drag += d.delta.dy;
        _dragN.value = _drag;
      },
      onVerticalDragEnd: (d) {
        final pos = _pos;
        final flung = pos - (d.primaryVelocity ?? 0) / 1800;
        _dragging = false;
        _drag = 0;
        _dragN.value = 0;
        _from = _to = pos;
        _choose(flung.round());
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: SizedBox(
          height: _rowH * _rows,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              stops: [0, 0.28, 0.72, 1],
            ).createShader(r),
            child: AnimatedBuilder(
              animation: Listenable.merge([_c, _dragN]),
              builder: (context, _) {
                final pos = _pos;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    for (int k = -halfRows; k <= halfRows; k++) _row(k, pos, base),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(int k, double pos, TextStyle base) {
    final centerRow = pos.round();
    final rowIdx = centerRow + k;
    final offset = rowIdx - pos;
    final d = offset.abs();
    final track = widget.tracks[_wrap(rowIdx)];
    return Positioned(
      left: 0,
      right: 0,
      top: (_rows - 1) / 2 * _rowH + offset * _rowH,
      height: _rowH,
      child: GestureDetector(
        onTap: () => _choose((pos + offset).round()),
        child: Center(
          child: Opacity(
            opacity: (1 - 0.38 * d).clamp(0.14, 1.0),
            child: Transform.scale(
              scale: (1 - 0.1 * d).clamp(0.72, 1.0),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  track.title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: base.copyWith(
                    fontWeight: d < 0.3 ? FontWeight.w600 : FontWeight.w400,
                    color: Colors.white,
                    shadows: const [Shadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 1.5))],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  final WallpaperTheme theme;
  const _Poster({required this.theme});

  @override
  Widget build(BuildContext context) {
    const empty = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF030712), Colors.black]),
      ),
    );
    if (theme.assetPath.isEmpty) return empty;
    return ListenableBuilder(
      listenable: ThemeBlurCache.instance,
      builder: (context, _) {
        final cached = ThemeBlurCache.instance.posterOf(theme.assetPath);
        if (cached != null) {
          return NativeStageFrame(
            image: cached,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            adaptiveStageFit: true,
          );
        }
        ThemeBlurCache.instance.ensurePoster(theme.assetPath);
        return Image.asset(
          theme.assetPath,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          frameBuilder: (_, child, frame, sync) => frame == null && !sync ? empty : child,
          errorBuilder: (_, __, ___) => empty,
        );
      },
    );
  }
}

class _SearchBar extends StatefulWidget {
  final ValueChanged<String> onSearch;
  final VoidCallback onClear;
  const _SearchBar({required this.onSearch, required this.onClear});

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final TextEditingController _c = Drafts.text('premium.search');

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: VSearchField(
        controller: _c,
        hint: 'Search...',
        height: 36,
        onChanged: (v) {
          setState(() {});
          if (v.trim().isEmpty) {
            widget.onClear();
          } else {
            widget.onSearch(v);
          }
        },
      ),
    );
  }
}
