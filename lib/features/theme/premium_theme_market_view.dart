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
  static const List<String> _categories = [
    'All',
    'Rooms',
    'Ocean',
    'Cosmos',
    'Cozy',
  ];

  String _query = '';
  int _catIndex = 0;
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

  String get _category => _categories[_catIndex.clamp(0, _categories.length - 1)];

  bool _matchesCategory(WallpaperTheme t, String cat) {
    if (cat == 'All') return true;
    final n = '${t.name} ${t.id} ${t.collection}'.toLowerCase();
    return switch (cat) {
      'Ocean' => n.contains('sea') || n.contains('ocean') || n.contains('rain') || n.contains('beach') || n.contains('water') || n.contains('lightning'),
      'Cosmos' => n.contains('nebula') || n.contains('space') || n.contains('star') || n.contains('moon') || n.contains('aurora') || n.contains('sky') || n.contains('cosmic'),
      'Cozy' => n.contains('candle') || n.contains('cat') || n.contains('fairy') || n.contains('desk') || n.contains('bedroom') || n.contains('fire'),
      _ => n.contains('room') || n.contains('suite') || n.contains('loft') || n.contains('sanctuary') || n.contains('studio') || n.contains('villa') || n.contains('observatory') || n.contains('bridge'),
    };
  }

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

  void _reload() {
    final rawAll = WallpaperCatalog.premiumThemes;
    final seenNames = <String>{};
    final all = <WallpaperTheme>[
      for (final t in rawAll)
        if (seenNames.add(t.name.toLowerCase().trim())) t,
    ];
    ThemePackStore.instance.loadPrices(all);
    final q = _query.trim().toLowerCase();
    final cat = _category;
    var found = all.where((t) {
      if (!_matchesCategory(t, cat)) return false;
      if (q.isEmpty) return true;
      return t.name.toLowerCase().contains(q) || t.id.contains(q);
    }).toList();
    if (found.isEmpty && cat == 'All' && q.isEmpty) found = all;
    if (found.isEmpty && cat != 'All') {
      final catMatches = all.where((t) => _matchesCategory(t, cat)).toList();
      if (q.isEmpty && catMatches.isNotEmpty) found = catMatches;
    }
    final keep = _selected?.id;
    setState(() {
      _shown = found;
      final i = keep == null ? -1 : found.indexWhere((t) => t.id == keep);
      _index = found.isEmpty ? 0 : (i >= 0 ? i : found.length ~/ 2);
      _from = _to = _index.toDouble();
      _dropFrames(all: true);
    });
    final s = _selected;
    if (s != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onPreviewTheme(s));
    }
  }

  void _selectCategory(int catIndex) {
    final clamped = catIndex.clamp(0, _categories.length - 1);
    if (clamped == _catIndex) return;
    setState(() => _catIndex = clamped);
    _reload();
  }

  Timer? _search;

  void _onSearch(String v) {
    _search?.cancel();
    if (v.trim().isEmpty) {
      _query = '';
      _reload();
      return;
    }
    _search = Timer(const Duration(milliseconds: 240), () {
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
    if (!widget.active || t.videoPath == null) return null;
    final dist = (i - _index).abs();
    if (dist > 2) return null;
    final shouldPlay = i == _index && !_dragging && !_move.isAnimating && PremiumAmbient.playing.value;
    final lf = (_live[i] ??= LiveFrames(
      themeMediaUrl(t.videoPath!),
      width: i == _index ? 420 : 260,
      fps: i == _index ? 20 : 12,
      autoplay: shouldPlay,
    ));
    if (shouldPlay) {
      lf.play();
    } else {
      lf.pause();
    }
    return lf.frame;
  }

  void _dropFrames({bool all = false}) {
    final keys = _live.keys.toList();
    for (final k in keys) {
      if (all || (k - _index).abs() > 2) {
        _live.remove(k)?.dispose();
      } else if (k != _index) {
        _live[k]?.pause();
      }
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
          // Dark atmospheric market scrim over the dimmed live video backdrop
          const IgnorePointer(
            child: ColoredBox(color: Color(0x8A030408)),
          ),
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
                      colors: [Color(0x06FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: _SearchBar(onSearch: _onSearch, onClear: _clearSearch)),
                          const SizedBox(width: 8),
                          VPress(
                            onTap: widget.onClose,
                            tooltip: 'Close',
                            child: const SizedBox(
                              width: 32,
                              height: 32,
                              child: Center(
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 20,
                                  color: Colors.white,
                                  shadows: [Shadow(color: Color(0xCC000000), blurRadius: 8)],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero).animate(anim),
                            child: child,
                          ),
                        ),
                        child: _shown.isEmpty
                            ? Center(
                                key: const ValueKey('market-empty'),
                                child: Padding(
                                  padding: EdgeInsets.only(left: isMobile ? 88 : 0, right: 16),
                                  child: Text(
                                    ThemeCloud.instance.failed ? 'The wallpapers could not be loaded.' : 'No matching wallpapers',
                                    textAlign: TextAlign.center,
                                    style: VType.callout(color: VColors.textSecondary),
                                  ),
                                ),
                              )
                            : LayoutBuilder(
                                key: ValueKey('market-$_category-$_query'),
                                builder: (context, box) {
                                  final availH = box.maxHeight;
                                  final compactH = availH < 680;
                                  final coverH = (availH * 0.48).clamp(192.0, isMobile ? 268.0 : 320.0);
                                  return Center(
                                    child: SingleChildScrollView(
                                      physics: const BouncingScrollPhysics(),
                                      padding: EdgeInsets.fromLTRB(isMobile ? 84 : 96, 4, 14, isMobile ? 78 : 40),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _coverFlow(isMobile, size.width, coverH: coverH, compactH: compactH),
                                          if (t != null) ...[
                                            if (t.tracks.isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              _tracks(t, compactH: compactH),
                                            ],
                                            const SizedBox(height: 12),
                                            Center(child: _apply(t)),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
                // Demure vertical slot-machine Category Wheel on left edge (41923-inspired)
                Positioned(
                  left: 6,
                  top: 76,
                  bottom: 132,
                  child: Center(
                    child: _CategorySlotWheel(
                      categories: _categories,
                      selected: _catIndex,
                      onSelect: _selectCategory,
                    ),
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
    Widget picture() {
      final posterFallback = _Poster(theme: t);
      if (frames == null) return posterFallback;
      return Stack(
        fit: StackFit.expand,
        children: [
          posterFallback,
          ValueListenableBuilder<ui.Image?>(
            valueListenable: frames,
            builder: (_, img, __) => img == null
                ? const SizedBox.shrink()
                : NativeStageFrame(image: img, fit: BoxFit.fill, filterQuality: FilterQuality.medium, adaptiveStageFit: false),
          ),
        ],
      );
    }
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
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00000000), Color(0x18000000), Color(0xB8000000)],
                                stops: [0.0, 0.58, 1.0],
                              ),
                            ),
                          ),
                          // Bottom-left card title in Fraunces font
                          Positioned(
                            left: 9,
                            right: 9,
                            bottom: 9,
                            child: IgnorePointer(
                              child: Text(
                                t.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: VType.geist(
                                  isCurrent ? 13.8 : 11.2,
                                  weight: FontWeight.w600,
                                  color: Colors.white,
                                  height: 1.14,
                                  letterSpacing: -0.25,
                                  shadows: const [Shadow(color: Color(0xD9000000), blurRadius: 8, offset: Offset(0, 1.5))],
                                ),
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
                          opacity: isCurrent ? 0.30 : 0.14,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.diagonal3Values(1, -1, 1),
                                  child: picture(),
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
            onTap: () async {
              if (_buying) return;
              setState(() => _buying = true);
              final outcome = await store.buy(t);
              if (!mounted) return;
              setState(() => _buying = false);
              await PurchaseNotice.show(context, outcome, bypassed: store.bypass);
              if (outcome == PurchaseOutcome.purchased && mounted) widget.onApplyTheme(t);
            },
            child: VGlass(
              material: VMaterial.elevated,
              radius: 999,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: _buying
                  ? const CupertinoActivityIndicator(color: Colors.white, radius: 8)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_rounded, size: 13.5, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(price, style: VType.geist(12.5, weight: FontWeight.w600, color: Colors.white)),
                      ],
                    ),
            ),
          ),
          if (store.bypass) ...[
            const SizedBox(width: 8),
            VPress(
              onTap: () {
                widget.onPreviewTheme(t);
                widget.onApplyTheme(t);
              },
              child: VGlass(
                material: VMaterial.elevated,
                radius: 999,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text('Set', style: VType.geist(12.0, weight: FontWeight.w600, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ],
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
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            adaptiveStageFit: false,
          );
        }
        ThemeBlurCache.instance.ensurePoster(theme.assetPath);
        if (theme.assetPath.startsWith('http://') || theme.assetPath.startsWith('https://')) {
          return Image.network(
            theme.assetPath,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            frameBuilder: (_, child, frame, sync) => frame == null && !sync ? empty : child,
            errorBuilder: (_, __, ___) => empty,
          );
        }
        return Image.asset(
          theme.assetPath,
          fit: BoxFit.fill,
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

/// Demure vertical slot-machine category selector along the left edge of the Market stage
/// with optical directional edge-fade blur + depth dissolve into ambient background.
class _CategorySlotWheel extends StatelessWidget {
  final List<String> categories;
  final int selected;
  final ValueChanged<int> onSelect;

  const _CategorySlotWheel({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -120) onSelect(selected + 1);
        if (v > 120) onSelect(selected - 1);
      },
      child: VGlass(
        material: VMaterial.resting,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
            stops: [0.0, 0.20, 0.80, 1.0],
          ).createShader(r),
          child: SizedBox(
            width: 82,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < categories.length; i++)
                  () {
                    final dist = (i - selected).abs();
                    final blurSigma = dist == 0 ? 0.0 : (dist == 1 ? 0.75 : 1.75);
                    final alpha = dist == 0 ? 1.0 : (dist == 1 ? 0.56 : 0.28);
                    return VPress(
                      onTap: () => onSelect(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        height: 32,
                        alignment: Alignment.centerLeft,
                        padding: EdgeInsets.only(left: i == selected ? 6 : 4, right: 4),
                        decoration: i == selected
                            ? BoxDecoration(
                                color: const Color(0x1CFFFFFF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0x36FFFFFF), width: 0.6),
                              )
                            : null,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          opacity: alpha,
                          child: ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                            child: Transform(
                              alignment: Alignment.centerLeft,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..rotateX((i - selected) * 0.26)
                                ..scaleByDouble(i == selected ? 1.04 : 0.94, i == selected ? 1.04 : 0.94, 1.0, 1.0),
                              child: Text(
                                categories[i],
                                maxLines: 1,
                                softWrap: false,
                                style: VType.callout(
                                  weight: i == selected ? FontWeight.w700 : FontWeight.w500,
                                  color: Colors.white,
                                ).copyWith(
                                  fontSize: i == selected ? 12.5 : 11.2,
                                  shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 8)],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
