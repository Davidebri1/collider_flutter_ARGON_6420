import 'dart:math' as math;
import 'dart:ui';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/edge_fade.dart';
import 'vision_tokens.dart';
import 'hues.dart';

export 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoIcons,
        CupertinoSwitch,
        CupertinoSlidingSegmentedControl,
        CupertinoSearchTextField,
        CupertinoScrollbar,
        CupertinoActivityIndicator,
        CupertinoButton,
        CupertinoColors;
export 'vision_tokens.dart';
export 'hues.dart';
export '../theme/edge_fade.dart';
export 'md_text.dart';
export 'detail_view.dart';

/// Glass material levels, mapped to the Collider depth planes.
enum VMaterial { prompt, resting, elevated, modal, work }

extension VMaterialX on VMaterial {
  Color get fill => switch (this) {
        VMaterial.prompt => VColors.glassPrompt,
        VMaterial.resting => VColors.glassResting,
        VMaterial.elevated => VColors.glassElevated,
        VMaterial.modal => VColors.glassModal,
        VMaterial.work => VColors.glassWork,
      };
  double get blur => 14;

  /// Pane glass carries a light top highlight; kit glass carries a crisp hairline.
  bool get pane => this == VMaterial.prompt || this == VMaterial.resting;
  Color get rim => switch (this) {
        VMaterial.prompt || VMaterial.resting => const Color(0x1FFFFFFF),
        VMaterial.elevated => const Color(0x26FFFFFF),
        VMaterial.modal => const Color(0x2EFFFFFF),
        VMaterial.work => const Color(0x2EFFFFFF),
      };
  List<BoxShadow> get shadow => pane ? VShadow.pane : VShadow.ornament;
}

/// One-pass glass surface: blur + material fill + hairline + specular rim.
/// Wrapped in RepaintBoundary and single-pass Gaussian blur for 0% idle GPU overhead and zero blue color bias.
class VGlass extends StatelessWidget {
  final Widget child;
  final VMaterial material;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? fill;
  final bool shadow;

  const VGlass({
    super.key,
    required this.child,
    this.material = VMaterial.resting,
    this.radius = VRadius.card,
    this.padding = EdgeInsets.zero,
    this.fill,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: r, boxShadow: shadow ? material.shadow : null),
        child: ClipRRect(
          borderRadius: r,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: material.blur, sigmaY: material.blur),
            child: CustomPaint(
              foregroundPainter: VGlassStroke(radius: radius, pane: material.pane),
              child: Container(
                padding: padding,
                decoration: BoxDecoration(color: fill ?? material.fill, borderRadius: r),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The hairline of a glass surface.
class VGlassStroke extends CustomPainter {
  final double radius;
  final bool pane;
  const VGlassStroke({required this.radius, this.pane = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = pane ? 0.7 : 0.9;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: pane
            ? const [Color(0x52FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x14FFFFFF)]
            : const [Color(0x40FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x12FFFFFF)],
        stops: pane ? const [0, 0.2, 0.8, 1] : const [0, 0.35, 0.65, 1],
      ).createShader(rect);
    final r = (radius - w / 2).clamp(0.0, size.shortestSide / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(w / 2), Radius.circular(r)), paint);
  }

  @override
  bool shouldRepaint(covariant VGlassStroke old) => old.radius != radius || old.pane != pane;
}

/// Recessed capsule (prompt capsule, Safari address bar).
class VRecessed extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double? height;
  const VRecessed({super.key, required this.child, this.radius = VRadius.full, this.padding = EdgeInsets.zero, this.height});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return CustomPaint(
      foregroundPainter: _RecessedEdge(radius),
      child: Container(
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x73000000), Color(0x4D000000), Color(0x4D000000)],
            stops: [0, 0.35, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _RecessedEdge extends CustomPainter {
  final double radius;
  const _RecessedEdge(this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x80FFFFFF)],
        stops: [0, 0.6, 1],
      ).createShader(rect);
    final r = (radius - 0.5).clamp(0.0, size.shortestSide / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(r)), paint);
  }

  @override
  bool shouldRepaint(covariant _RecessedEdge old) => old.radius != radius;
}

/// Click-away layer behind an overlay.
class VScrim extends StatelessWidget {
  final VoidCallback? onTap;
  final bool blur;
  final bool soft;

  const VScrim({super.key, this.onTap, this.blur = true, this.soft = false});

  @override
  Widget build(BuildContext context) {
    final dim = Container(color: soft ? const Color(0x0E000000) : const Color(0x1C000000));
    if (!blur || soft) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: dim,
      );
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: dim,
        ),
      ),
    );
  }
}

/// Press physics from the kit: scale 0.97, look glow on hover/press.
class VPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;
  final double minHitSize;
  const VPress({
    super.key,
    required this.child,
    this.onTap,
    this.tooltip,
    this.minHitSize = 0,
  });

  @override
  State<VPress> createState() => _VPressState();
}

class _GlowPainter extends CustomPainter {
  final ValueNotifier<Offset?> at;
  final Animation<double> amount;
  _GlowPainter(this.at, this.amount) : super(repaint: Listenable.merge([at, amount]));

  @override
  void paint(Canvas canvas, Size size) {
    final a = amount.value;
    if (a <= 0.001 || size.isEmpty) return;
    final c = at.value ?? size.center(Offset.zero);
    final r = (size.longestSide * 0.7).clamp(22.0, 180.0);
    final radius = Radius.circular((size.shortestSide / 2).clamp(0.0, 22.0));
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, radius));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.2 * a),
            Colors.white.withValues(alpha: 0.07 * a),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) => false;
}

class _VPressState extends State<VPress> with SingleTickerProviderStateMixin {
  bool _down = false;
  bool _over = false;
  final ValueNotifier<Offset?> _at = ValueNotifier(null);
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));

  void _light() => _glow.animateTo(
        _down ? 1.0 : (_over ? 0.6 : 0.0),
        duration: Duration(milliseconds: _down ? 90 : 320),
        curve: _down ? Curves.easeOut : Curves.easeOutCubic,
      );

  @override
  void dispose() {
    _glow.dispose();
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    Widget inner = AnimatedScale(
      scale: _down ? VMotion.pressedScale : 1,
      duration: _down ? VMotion.fast : const Duration(milliseconds: 340),
      curve: _down ? Curves.easeOutCubic : Curves.easeOutBack,
      child: CustomPaint(foregroundPainter: _GlowPainter(_at, _glow), child: widget.child),
    );
    if (widget.minHitSize > 0) {
      inner = ConstrainedBox(
        constraints: BoxConstraints(minWidth: widget.minHitSize, minHeight: widget.minHitSize),
        child: Center(widthFactor: 1, heightFactor: 1, child: inner),
      );
    }
    Widget w = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: enabled
          ? (e) {
              _over = true;
              _at.value = e.localPosition;
              _light();
            }
          : null,
      onHover: enabled ? (e) => _at.value = e.localPosition : null,
      onExit: enabled
          ? (_) {
              _over = false;
              _light();
            }
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled
            ? (d) {
                _at.value = d.localPosition;
                setState(() => _down = true);
                _light();
                HapticFeedback.selectionClick();
              }
            : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                _light();
              }
            : null,
        onTapCancel: enabled
            ? () {
                setState(() => _down = false);
                _light();
              }
            : null,
        child: inner,
      ),
    );
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      w = Tooltip(
        message: widget.tooltip!,
        excludeFromSemantics: true,
        waitDuration: const Duration(milliseconds: 550),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xEB141620),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: const Color(0x38FFFFFF), width: 0.6),
          boxShadow: VShadow.subtle,
        ),
        textStyle: VType.caption(color: VColors.textPrimary, weight: FontWeight.w500),
        child: w,
      );
    }
    return w;
  }
}

/// Circular glass icon button (close, back, more, rail and dock items).
class VCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final bool selected;
  final bool floating; // own blur when floating directly over the wallpaper
  final String? tooltip;
  final Color? iconColor;

  const VCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 36,
    this.selected = false,
    this.floating = false,
    this.tooltip,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final core = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? VColors.fillActive : (floating ? VColors.glassElevated : VColors.fillCell),
        border: Border.all(color: selected ? const Color(0x4DFFFFFF) : const Color(0x22FFFFFF), width: 0.6),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: size * 0.46,
        color: iconColor ?? vHueFor(icon) ?? (selected ? VColors.textPrimary : VColors.textSecondary),
      ),
    );
    final body = floating
        ? ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: VBlur.medium, sigmaY: VBlur.medium),
              child: core,
            ),
          )
        : core;
    return Semantics(
      button: true,
      label: tooltip,
      child: VPress(onTap: onTap, tooltip: tooltip, child: body),
    );
  }
}

enum VButtonVariant { primary, secondary, ghost, destructive }

/// Kit Button: height 48 (36 dense), capsule, label 15/500.
class VButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final VButtonVariant variant;
  final bool dense;
  final bool expand;

  const VButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.variant = VButtonVariant.secondary,
    this.dense = false,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border) = switch (variant) {
      VButtonVariant.primary => (VColors.accentBlue, Colors.white, Colors.transparent),
      VButtonVariant.destructive => (VColors.accentRed, Colors.white, Colors.transparent),
      VButtonVariant.secondary => (VColors.overlayLight, VColors.textPrimary, VColors.borderLight),
      VButtonVariant.ghost => (Colors.transparent, VColors.textPrimary, Colors.transparent),
    };
    final h = dense ? 36.0 : 48.0;
    return VPress(
      onTap: onTap,
      child: Container(
        height: h,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(horizontal: dense ? VSpace.md : VSpace.lg),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: border, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: dense ? 15 : 17, color: fg),
              const SizedBox(width: VSpace.xs - 2),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.callout(color: fg, weight: FontWeight.w600).copyWith(fontSize: dense ? VType.sm : VType.md),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating capsule ornament (dock, toolbars, transport, URL bar).
class VOrnament extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Axis axis;
  const VOrnament({super.key, required this.child, this.padding = const EdgeInsets.all(6), this.axis = Axis.horizontal});

  @override
  Widget build(BuildContext context) {
    return VGlass(
      material: VMaterial.elevated,
      radius: VRadius.full,
      padding: padding,
      child: child,
    );
  }
}

class VRailItem {
  final IconData icon;
  final String label;
  final String? iconKey;
  const VRailItem(this.icon, this.label, [this.iconKey]);
}

/// Free-standing multi-layer Windows 11 / macOS / SeelenUI 3D colored OS icon.
class VOsAppIcon extends StatelessWidget {
  final String? iconKey;
  final IconData? fallbackIcon;
  final double size;
  final bool selected;
  final bool dimmed;

  const VOsAppIcon({
    super.key,
    this.iconKey,
    this.fallbackIcon,
    this.size = 34,
    this.selected = false,
    this.dimmed = false,
  });

  static (List<Color>, String) _specFor(String? key, IconData? icon) {
    final k = (key ?? '').toLowerCase();
    if (k == 'home' || k == 'compose' || k == 'home_compose' || icon == Icons.home_rounded || icon == Icons.edit_note_rounded || icon == Icons.chat_bubble_rounded) {
      return (const [Color(0xFFF97316), Color(0xFF38BDF8), Color(0xFFFDE047)], 'home');
    }
    if (k == 'settings' || k == 'system' || icon == Icons.tune_rounded || icon == Icons.settings_suggest_outlined || icon == Icons.settings_rounded) {
      return (const [Color(0xFFE2E8F0), Color(0xFF94A3B8), Color(0xFF0284C7)], 'settings');
    }
    if (k == 'apps' || icon == Icons.apps_rounded || icon == Icons.grid_view_rounded) {
      return (const [Color(0xFF38BDF8), Color(0xFF2563EB), Color(0xFF6366F1)], 'apps');
    }
    if (k == 'boards' || icon == Icons.dashboard_rounded) {
      return (const [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF1D4ED8)], 'boards');
    }
    if (k == 'smart_gen' || k == 'smartgen' || k == 'cards' || k == 'generated' || icon == Icons.style_rounded) {
      return (const [Color(0xFFA855F7), Color(0xFF38BDF8), Color(0xFFFBBF24)], 'smart_gen');
    }
    if (k == 'discover' || icon == Icons.explore_outlined) {
      return (const [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFFFF453A)], 'discover');
    }
    if (k == 'theme_gallery' || k == 'gallery' || k == 'free' || k == 'images' || icon == Icons.collections_rounded || icon == Icons.collections_outlined) {
      return (const [Color(0xFF38BDF8), Color(0xFF34D399), Color(0xFFFBBF24)], 'theme_gallery');
    }
    if (k == 'premium_market' || k == 'premium' || k == 'live' || k == 'videos' || icon == Icons.workspace_premium_rounded) {
      return (const [Color(0xFFC084FC), Color(0xFF6366F1), Color(0xFFFBBF24)], 'premium_market');
    }
    if (k == 'files' || k == 'all' || icon == Icons.folder_open_rounded) {
      return (const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFF2563EB)], 'files');
    }
    if (k == 'uploaded' || k == 'attachments' || icon == Icons.attach_file_rounded) {
      return (const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFF0284C7)], 'uploaded');
    }
    if (k == 'purchased') {
      return (const [Color(0xFFC084FC), Color(0xFF7C3AED), Color(0xFFF59E0B)], 'purchased');
    }
    if (k == 'downloaded') {
      return (const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFF10B981)], 'downloaded');
    }
    if (k == 'documents' || k == 'artifacts' || icon == Icons.description_outlined) {
      return (const [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFFFBBF24)], 'documents');
    }
    if (k == 'music' || icon == Icons.music_note_rounded) {
      return (const [Color(0xFFFF6B8B), Color(0xFFF43F5E), Color(0xFFFBBF24)], 'music');
    }
    if (k == 'browser' || k == 'engine' || k == 'tabs' || icon == Icons.tab_rounded || icon == Icons.travel_explore_rounded) {
      return (const [Color(0xFF34D399), Color(0xFF38BDF8), Color(0xFF2563EB)], 'browser');
    }
    if (k == 'new' || icon == Icons.add_rounded) {
      return (const [Color(0xFF34D399), Color(0xFF10B981), Color(0xFF059669)], 'new');
    }
    if (k == 'history' || icon == Icons.history_rounded || icon == Icons.forum_outlined) {
      return (const [Color(0xFFFBBF24), Color(0xFFF59E0B), Color(0xFF38BDF8)], 'history');
    }
    if (k == 'search' || icon == Icons.search_rounded) {
      return (const [Color(0xFF38BDF8), Color(0xFF34D399), Color(0xFF3B82F6)], 'search');
    }
    if (k == 'canvas' || icon == Icons.crop_free_rounded) {
      return (const [Color(0xFF2DD4BF), Color(0xFF38BDF8), Color(0xFFA855F7)], 'canvas');
    }
    if (k == 'genie' || k == 'outputs' || icon == Icons.assistant_rounded || icon == Icons.output_rounded) {
      return (const [Color(0xFFF472B6), Color(0xFFA855F7), Color(0xFFFBBF24)], 'genie');
    }
    return (const [Color(0xFF38BDF8), Color(0xFF3B82F6), Color(0xFF1D4ED8)], 'compose');
  }

  @override
  Widget build(BuildContext context) {
    final (colors, glyphKind) = _specFor(iconKey, fallbackIcon);
    return AnimatedOpacity(
      duration: VMotion.fast,
      opacity: dimmed ? 0.46 : 1.0,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          size: Size.square(size),
          painter: _OsAppIconPainter(colors: colors, kind: glyphKind, selected: selected),
        ),
      ),
    );
  }
}

class _OsAppIconPainter extends CustomPainter {
  final List<Color> colors;
  final String kind;
  final bool selected;
  const _OsAppIconPainter({required this.colors, required this.kind, this.selected = false});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    final shadowPaint = Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8);

    Shader grad(Rect bounds, List<Color> cols, {Alignment begin = Alignment.topLeft, Alignment end = Alignment.bottomRight}) =>
        LinearGradient(begin: begin, end: end, colors: cols).createShader(bounds);

    switch (kind) {
      case 'home':
      case 'compose':
        // Full-color 3D Home House silhouette (coral-terracotta roof + cream facade + amber window + cobalt door)
        final wallRect = Rect.fromCenter(center: center + Offset(0, r * 0.24), width: r * 1.26, height: r * 0.96);
        final wallRRect = RRect.fromRectAndCorners(
          wallRect,
          bottomLeft: Radius.circular(r * 0.22),
          bottomRight: Radius.circular(r * 0.22),
          topLeft: Radius.circular(r * 0.06),
          topRight: Radius.circular(r * 0.06),
        );
        canvas.drawRRect(wallRRect.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(
          wallRRect,
          Paint()..shader = grad(wallRect, const [Color(0xFFFFFBEB), Color(0xFFFDE68A)]),
        );
        // Chimney on upper right
        final chimney = RRect.fromRectAndRadius(
          Rect.fromLTWH(center.dx + r * 0.28, center.dy - r * 0.68, r * 0.24, r * 0.36),
          Radius.circular(r * 0.06),
        );
        canvas.drawRRect(chimney, Paint()..color = const Color(0xFFEA580C));
        // Sunlit warm coral-crimson pitched roof
        final roof = Path()
          ..moveTo(center.dx, center.dy - r * 0.78)
          ..lineTo(center.dx + r * 0.88, center.dy - r * 0.04)
          ..lineTo(center.dx + r * 0.70, center.dy + r * 0.08)
          ..lineTo(center.dx, center.dy - r * 0.50)
          ..lineTo(center.dx - r * 0.70, center.dy + r * 0.08)
          ..lineTo(center.dx - r * 0.88, center.dy - r * 0.04)
          ..close();
        canvas.drawPath(roof.shift(const Offset(0, 1.8)), shadowPaint);
        canvas.drawPath(
          roof,
          Paint()..shader = grad(Rect.fromCircle(center: center, radius: r), const [Color(0xFFFF6B6B), Color(0xFFEF4444), Color(0xFFEA580C)]),
        );
        // Glowing golden window on left + sapphire front door on right
        final winRect = Rect.fromLTWH(wallRect.left + r * 0.20, wallRect.top + r * 0.28, r * 0.34, r * 0.34);
        canvas.drawRRect(
          RRect.fromRectAndRadius(winRect, Radius.circular(r * 0.08)),
          Paint()..shader = grad(winRect, const [Color(0xFFFDE047), Color(0xFFF59E0B)]),
        );
        final doorRect = Rect.fromLTWH(wallRect.right - r * 0.52, wallRect.top + r * 0.24, r * 0.34, wallRect.height - r * 0.24);
        canvas.drawRRect(
          RRect.fromRectAndCorners(doorRect, topLeft: Radius.circular(r * 0.14), topRight: Radius.circular(r * 0.14), bottomRight: Radius.circular(r * 0.06)),
          Paint()..shader = grad(doorRect, const [Color(0xFF38BDF8), Color(0xFF2563EB)]),
        );
        canvas.drawCircle(Offset(doorRect.right - r * 0.09, doorRect.center.dy + r * 0.04), r * 0.045, Paint()..color = const Color(0xFFFDE047));

      case 'settings':
        const toothCount = 8;
        final outerR = r * 0.88;
        final bodyR = r * 0.66;
        final innerR = r * 0.38;
        final shadowCenter = Offset(center.dx, center.dy + 1.8);
        for (int i = 0; i < toothCount; i++) {
          final a = i * (2 * math.pi / toothCount);
          canvas.save();
          canvas.translate(shadowCenter.dx, shadowCenter.dy);
          canvas.rotate(a);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(0, -bodyR * 0.95), width: r * 0.34, height: outerR - bodyR * 0.42),
              Radius.circular(r * 0.08),
            ),
            shadowPaint,
          );
          canvas.restore();
        }
        canvas.drawCircle(shadowCenter, bodyR, shadowPaint);
        final gearPaint = Paint()
          ..shader = grad(
            Rect.fromCircle(center: center, radius: outerR),
            const [Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF64748B)],
          );
        for (int i = 0; i < toothCount; i++) {
          final a = i * (2 * math.pi / toothCount);
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(a);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(0, -bodyR * 0.95), width: r * 0.34, height: outerR - bodyR * 0.42),
              Radius.circular(r * 0.08),
            ),
            gearPaint,
          );
          canvas.restore();
        }
        canvas.drawCircle(center, bodyR, gearPaint);
        canvas.drawCircle(
          center,
          innerR,
          Paint()
            ..shader = grad(
              Rect.fromCircle(center: center, radius: innerR),
              const [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF1E3A8A)],
            ),
        );
        canvas.drawCircle(
          center,
          innerR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withValues(alpha: 0.85),
        );

      case 'apps':
        final tileColors = const [
          [Color(0xFFFF7A95), Color(0xFFF43F5E)], // Coral Rose
          [Color(0xFF34D399), Color(0xFF059669)], // Emerald Teal
          [Color(0xFFFDE047), Color(0xFFF59E0B)], // Warm Gold
          [Color(0xFFA78BFA), Color(0xFF6D28D9)], // Vivid Violet
        ];
        final tileS = r * 0.72;
        final gap = r * 0.14;
        int idx = 0;
        for (int row = 0; row < 2; row++) {
          for (int col = 0; col < 2; col++) {
            final dx = center.dx + (col == 0 ? -(tileS / 2 + gap / 2) : (tileS / 2 + gap / 2));
            final dy = center.dy + (row == 0 ? -(tileS / 2 + gap / 2) : (tileS / 2 + gap / 2));
            final rectItem = Rect.fromCenter(center: Offset(dx, dy), width: tileS, height: tileS);
            final tr = RRect.fromRectAndRadius(rectItem, Radius.circular(r * 0.16));
            canvas.drawRRect(tr.shift(const Offset(0, 1.8)), shadowPaint);
            canvas.drawRRect(tr, Paint()..shader = grad(rectItem, tileColors[idx++]));
          }
        }

      case 'smart_gen':
        final cards = [
          (Rect.fromCenter(center: center + Offset(-r * 0.36, 0), width: r * 0.72, height: r * 1.44), const [Color(0xFF38BDF8), Color(0xFF0284C7)]),
          (Rect.fromCenter(center: center + Offset(r * 0.36, -r * 0.38), width: r * 0.72, height: r * 0.66), const [Color(0xFFF472B6), Color(0xFFDB2777)]),
          (Rect.fromCenter(center: center + Offset(r * 0.36, r * 0.38), width: r * 0.72, height: r * 0.66), const [Color(0xFFFBBF24), Color(0xFFD97706)]),
        ];
        for (final (rectItem, cols) in cards) {
          final rr = RRect.fromRectAndRadius(rectItem, Radius.circular(r * 0.18));
          canvas.drawRRect(rr.shift(const Offset(0, 1.8)), shadowPaint);
          canvas.drawRRect(rr, Paint()..shader = grad(rectItem, cols));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(rectItem.left + r * 0.10, rectItem.top + r * 0.12, rectItem.width - r * 0.20, r * 0.12),
              Radius.circular(r * 0.05),
            ),
            Paint()..color = Colors.white.withValues(alpha: 0.85),
          );
        }

      case 'discover':
        final starPath = Path()
          ..moveTo(center.dx, center.dy - r * 0.90)
          ..lineTo(center.dx + r * 0.26, center.dy - r * 0.26)
          ..lineTo(center.dx + r * 0.90, center.dy)
          ..lineTo(center.dx + r * 0.26, center.dy + r * 0.26)
          ..lineTo(center.dx, center.dy + r * 0.90)
          ..lineTo(center.dx - r * 0.26, center.dy + r * 0.26)
          ..lineTo(center.dx - r * 0.90, center.dy)
          ..lineTo(center.dx - r * 0.26, center.dy - r * 0.26)
          ..close();
        canvas.drawPath(starPath.shift(const Offset(0, 1.8)), shadowPaint);
        canvas.drawPath(
          starPath,
          Paint()
            ..shader = grad(
              Rect.fromCircle(center: center, radius: r * 0.90),
              const [Color(0xFF38BDF8), Color(0xFF6366F1), Color(0xFFF43F5E)],
            ),
        );
        canvas.drawCircle(center, r * 0.20, Paint()..color = Colors.white);

      case 'theme_gallery':
        final frameRect = Rect.fromCenter(center: center, width: r * 1.62, height: r * 1.28);
        final frameRRect = RRect.fromRectAndRadius(frameRect, Radius.circular(r * 0.24));
        canvas.drawRRect(frameRRect.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(
          frameRRect,
          Paint()..shader = grad(frameRect, const [Color(0xFF38BDF8), Color(0xFF1D4ED8)]),
        );
        canvas.drawCircle(
          Offset(frameRect.left + r * 0.44, frameRect.top + r * 0.38),
          r * 0.20,
          Paint()..color = const Color(0xFFFDE047),
        );
        final mountain = Path()
          ..moveTo(frameRect.left + r * 0.10, frameRect.bottom - r * 0.12)
          ..lineTo(frameRect.left + r * 0.65, frameRect.top + r * 0.56)
          ..lineTo(frameRect.left + r * 1.05, frameRect.bottom - r * 0.30)
          ..lineTo(frameRect.right - r * 0.32, frameRect.top + r * 0.68)
          ..lineTo(frameRect.right - r * 0.10, frameRect.bottom - r * 0.12)
          ..close();
        canvas.drawPath(mountain, Paint()..color = const Color(0xFF34D399));

      case 'premium_market':
        final screenRect = Rect.fromCenter(center: center, width: r * 1.66, height: r * 1.24);
        final screenRRect = RRect.fromRectAndRadius(screenRect, Radius.circular(r * 0.24));
        canvas.drawRRect(screenRRect.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(
          screenRRect,
          Paint()..shader = grad(screenRect, const [Color(0xFFC084FC), Color(0xFF4F46E5), Color(0xFF0F172A)]),
        );
        final playPath = Path()
          ..moveTo(center.dx - r * 0.18, center.dy - r * 0.34)
          ..lineTo(center.dx + r * 0.36, center.dy)
          ..lineTo(center.dx - r * 0.18, center.dy + r * 0.34)
          ..close();
        canvas.drawPath(playPath.shift(const Offset(0, 1.2)), shadowPaint);
        canvas.drawPath(playPath, Paint()..color = const Color(0xFFFDE047));

      case 'files':
      case 'uploaded':
      case 'downloaded':
        final backRect = Rect.fromCenter(center: center + Offset(0, -r * 0.08), width: r * 1.62, height: r * 1.18);
        final backTab = Path()
          ..moveTo(backRect.left, backRect.top + r * 0.24)
          ..lineTo(backRect.left, backRect.top + r * 0.12)
          ..quadraticBezierTo(backRect.left, backRect.top, backRect.left + r * 0.16, backRect.top)
          ..lineTo(backRect.left + r * 0.64, backRect.top)
          ..lineTo(backRect.left + r * 0.82, backRect.top + r * 0.20)
          ..lineTo(backRect.right - r * 0.16, backRect.top + r * 0.20)
          ..quadraticBezierTo(backRect.right, backRect.top + r * 0.20, backRect.right, backRect.top + r * 0.36)
          ..lineTo(backRect.right, backRect.bottom - r * 0.16)
          ..quadraticBezierTo(backRect.right, backRect.bottom, backRect.right - r * 0.16, backRect.bottom)
          ..lineTo(backRect.left + r * 0.16, backRect.bottom)
          ..quadraticBezierTo(backRect.left, backRect.bottom, backRect.left, backRect.bottom - r * 0.16)
          ..close();
        canvas.drawPath(backTab.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawPath(backTab, Paint()..color = const Color(0xFFD97706));
        final frontRect = Rect.fromCenter(center: center + Offset(0, r * 0.14), width: r * 1.64, height: r * 1.00);
        final frontPocket = RRect.fromRectAndRadius(frontRect, Radius.circular(r * 0.20));
        canvas.drawRRect(
          frontPocket,
          Paint()..shader = grad(frontRect, const [Color(0xFFFDE047), Color(0xFFF59E0B)]),
        );
        final claspRect = Rect.fromCenter(center: Offset(center.dx, frontRect.bottom - r * 0.14), width: r * 0.66, height: r * 0.20);
        canvas.drawRRect(
          RRect.fromRectAndRadius(claspRect, Radius.circular(r * 0.08)),
          Paint()..color = kind == 'downloaded' ? const Color(0xFF10B981) : const Color(0xFF2563EB),
        );

      case 'purchased':
        final handlePaint = Paint()
          ..color = const Color(0xFFFDE047)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.14
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCenter(center: center + Offset(0, -r * 0.38), width: r * 0.68, height: r * 0.60),
          math.pi,
          math.pi,
          false,
          handlePaint,
        );
        final bagRect = Rect.fromCenter(center: center + Offset(0, r * 0.16), width: r * 1.42, height: r * 1.14);
        final bagRRect = RRect.fromRectAndRadius(bagRect, Radius.circular(r * 0.22));
        canvas.drawRRect(bagRRect.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(bagRRect, Paint()..shader = grad(bagRect, const [Color(0xFFC084FC), Color(0xFF7C3AED)]));
        canvas.drawCircle(center + Offset(0, r * 0.16), r * 0.24, Paint()..color = const Color(0xFFFDE047));

      case 'documents':
        final pageRect = Rect.fromCenter(center: center + Offset(0, r * 0.04), width: r * 1.28, height: r * 1.56);
        final pageRRect = RRect.fromRectAndRadius(pageRect, Radius.circular(r * 0.18));
        canvas.drawRRect(pageRRect.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(pageRRect, Paint()..shader = grad(pageRect, const [Color(0xFF38BDF8), Color(0xFF0284C7)]));
        for (int i = -1; i <= 1; i++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(center.dx + i * r * 0.34, pageRect.top + r * 0.04), width: r * 0.14, height: r * 0.24),
              Radius.circular(r * 0.06),
            ),
            Paint()..color = const Color(0xFF0F172A),
          );
        }
        final rulePaint = Paint()
          ..color = Colors.white
          ..strokeWidth = r * 0.12
          ..strokeCap = StrokeCap.round;
        for (int i = 0; i < 3; i++) {
          final y = center.dy - r * 0.22 + i * r * 0.30;
          canvas.drawLine(
            Offset(center.dx - r * 0.36, y),
            Offset(center.dx + (i == 2 ? r * 0.14 : r * 0.36), y),
            rulePaint,
          );
        }

      case 'music':
        final noteBounds = Rect.fromCircle(center: center, radius: r * 0.85);
        final noteShader = grad(noteBounds, const [Color(0xFFFF6B8B), Color(0xFFF43F5E), Color(0xFFF59E0B)]);
        final stemPaint = Paint()
          ..shader = noteShader
          ..strokeWidth = r * 0.18
          ..strokeCap = StrokeCap.round;
        final leftX = center.dx - r * 0.24;
        final rightX = center.dx + r * 0.38;
        final topY = center.dy - r * 0.58;
        final botY = center.dy + r * 0.34;
        canvas.drawLine(Offset(leftX, botY), Offset(leftX, topY + r * 0.12), stemPaint);
        canvas.drawLine(Offset(rightX, botY - r * 0.10), Offset(rightX, topY), stemPaint);
        final beam = Path()
          ..moveTo(leftX - r * 0.08, topY + r * 0.06)
          ..lineTo(rightX + r * 0.08, topY - r * 0.08)
          ..lineTo(rightX + r * 0.08, topY + r * 0.18)
          ..lineTo(leftX - r * 0.08, topY + r * 0.32)
          ..close();
        canvas.drawPath(beam.shift(const Offset(0, 1.5)), shadowPaint);
        canvas.drawPath(beam, Paint()..shader = noteShader);
        final ovalL = Rect.fromCenter(center: Offset(leftX - r * 0.12, botY + r * 0.06), width: r * 0.50, height: r * 0.38);
        final ovalR = Rect.fromCenter(center: Offset(rightX - r * 0.12, botY - r * 0.06), width: r * 0.50, height: r * 0.38);
        canvas.drawOval(ovalL.shift(const Offset(0, 1.5)), shadowPaint);
        canvas.drawOval(ovalR.shift(const Offset(0, 1.5)), shadowPaint);
        canvas.drawOval(ovalL, Paint()..shader = noteShader);
        canvas.drawOval(ovalR, Paint()..shader = noteShader);

      case 'browser':
        final globeR = r * 0.78;
        final ringBounds = Rect.fromCircle(center: center, radius: globeR);
        canvas.drawCircle(
          center + const Offset(0, 1.8),
          globeR,
          Paint()
            ..color = const Color(0x55000000)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.24
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
        );
        canvas.drawArc(
          ringBounds,
          -math.pi * 0.85,
          math.pi * 1.45,
          false,
          Paint()
            ..shader = grad(ringBounds, const [Color(0xFF34D399), Color(0xFF38BDF8), Color(0xFF2563EB)])
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.28
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawArc(
          ringBounds.deflate(r * 0.22),
          math.pi * 0.10,
          math.pi * 1.25,
          false,
          Paint()
            ..shader = grad(ringBounds, const [Color(0xFF38BDF8), Color(0xFF1D4ED8)])
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.24
            ..strokeCap = StrokeCap.round,
        );

      case 'boards':
        final colW = r * 0.44;
        final gap = r * 0.14;
        final colHeights = [r * 1.48, r * 1.18, r * 1.34];
        final colGrads = const [
          [Color(0xFF38BDF8), Color(0xFF0284C7)],
          [Color(0xFFFBBF24), Color(0xFFD97706)],
          [Color(0xFF34D399), Color(0xFF059669)],
        ];
        for (int i = 0; i < 3; i++) {
          final cx = center.dx + (i - 1) * (colW + gap);
          final topY = center.dy - r * 0.72;
          final rectItem = Rect.fromLTWH(cx - colW / 2, topY, colW, colHeights[i]);
          final rr = RRect.fromRectAndRadius(rectItem, Radius.circular(r * 0.14));
          canvas.drawRRect(rr.shift(const Offset(0, 1.8)), shadowPaint);
          canvas.drawRRect(rr, Paint()..shader = grad(rectItem, colGrads[i]));
        }

      case 'canvas':
        final pA = center + Offset(-r * 0.44, -r * 0.34);
        final pB = center + Offset(r * 0.46, -r * 0.18);
        final pC = center + Offset(-r * 0.06, r * 0.48);
        final lineP = Paint()
          ..color = const Color(0xFF38BDF8)
          ..strokeWidth = r * 0.14
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(pA, pB, lineP);
        canvas.drawLine(pB, pC, lineP);
        canvas.drawLine(pC, pA, lineP);
        for (final (pt, col) in [
          (pA, const Color(0xFF2DD4BF)),
          (pB, const Color(0xFFA855F7)),
          (pC, const Color(0xFFFBBF24)),
        ]) {
          canvas.drawCircle(pt + const Offset(0, 1.6), r * 0.28, shadowPaint);
          canvas.drawCircle(pt, r * 0.28, Paint()..color = col);
          canvas.drawCircle(pt, r * 0.11, Paint()..color = Colors.white);
        }

      case 'new':
        // Sculpted 3D Compose Sheet + Diagonal Stylus Pencil (no medical cross!)
        final noteRect = Rect.fromCenter(center: center + Offset(-r * 0.08, r * 0.06), width: r * 1.24, height: r * 1.38);
        final noteRRect = RRect.fromRectAndRadius(noteRect, Radius.circular(r * 0.26));
        canvas.drawRRect(noteRRect.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(
          noteRRect,
          Paint()..shader = grad(noteRect, const [Color(0xFF38BDF8), Color(0xFF0284C7)]),
        );
        final lPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.90)
          ..strokeWidth = r * 0.11
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(noteRect.left + r * 0.26, noteRect.top + r * 0.42), Offset(noteRect.right - r * 0.34, noteRect.top + r * 0.42), lPaint);
        canvas.drawLine(Offset(noteRect.left + r * 0.26, noteRect.top + r * 0.72), Offset(noteRect.right - r * 0.44, noteRect.top + r * 0.72), lPaint);
        canvas.drawLine(Offset(noteRect.left + r * 0.26, noteRect.top + r * 1.02), Offset(noteRect.right - r * 0.56, noteRect.top + r * 1.02), lPaint);
        // Diagonal golden-amber pencil over top-right corner
        canvas.save();
        canvas.translate(center.dx + r * 0.24, center.dy - r * 0.14);
        canvas.rotate(-math.pi / 4);
        final penRect = Rect.fromCenter(center: Offset.zero, width: r * 1.04, height: r * 0.28);
        final penRRect = RRect.fromRectAndRadius(penRect, Radius.circular(r * 0.10));
        canvas.drawRRect(penRRect.shift(const Offset(0, 1.5)), shadowPaint);
        canvas.drawRRect(penRRect, Paint()..shader = grad(penRect, const [Color(0xFFFDE047), Color(0xFFF97316)]));
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(penRect.left, penRect.top, r * 0.22, penRect.height), Radius.circular(r * 0.08)),
          Paint()..color = Colors.white,
        );
        canvas.restore();

      case 'history':
        final backRect = Rect.fromCenter(center: center + Offset(r * 0.24, -r * 0.22), width: r * 1.12, height: r * 0.84);
        final backBubble = RRect.fromRectAndRadius(backRect, Radius.circular(r * 0.24));
        canvas.drawRRect(backBubble.shift(const Offset(0, 1.8)), shadowPaint);
        canvas.drawRRect(
          backBubble,
          Paint()..shader = grad(backRect, const [Color(0xFF38BDF8), Color(0xFF0284C7)]),
        );
        final frontRect = Rect.fromCenter(center: center + Offset(-r * 0.16, r * 0.18), width: r * 1.24, height: r * 0.94);
        final frontBubble = RRect.fromRectAndRadius(frontRect, Radius.circular(r * 0.26));
        canvas.drawRRect(frontBubble.shift(const Offset(0, 2.0)), shadowPaint);
        canvas.drawRRect(
          frontBubble,
          Paint()..shader = grad(frontRect, const [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFD97706)]),
        );
        final lineP = Paint()
          ..color = const Color(0xFF1E293B)
          ..strokeWidth = r * 0.12
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(frontRect.left + r * 0.24, frontRect.top + r * 0.32),
          Offset(frontRect.right - r * 0.24, frontRect.top + r * 0.32),
          lineP,
        );
        canvas.drawLine(
          Offset(frontRect.left + r * 0.24, frontRect.top + r * 0.58),
          Offset(frontRect.right - r * 0.44, frontRect.top + r * 0.58),
          lineP,
        );

      case 'search':
        final lensCenter = center + Offset(-r * 0.16, -r * 0.16);
        final lensR = r * 0.52;
        final handleEnd = center + Offset(r * 0.68, r * 0.68);
        canvas.drawLine(
          lensCenter + Offset(r * 0.36, r * 0.36) + const Offset(0, 1.8),
          handleEnd + const Offset(0, 1.8),
          Paint()
            ..color = const Color(0x66000000)
            ..strokeWidth = r * 0.26
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
        );
        canvas.drawLine(
          lensCenter + Offset(r * 0.34, r * 0.34),
          handleEnd,
          Paint()
            ..color = const Color(0xFF38BDF8)
            ..strokeWidth = r * 0.24
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(lensCenter + const Offset(0, 1.8), lensR, shadowPaint);
        canvas.drawCircle(
          lensCenter,
          lensR,
          Paint()..color = const Color(0x551E293B),
        );
        final rimBounds = Rect.fromCircle(center: lensCenter, radius: lensR);
        canvas.drawCircle(
          lensCenter,
          lensR,
          Paint()
            ..shader = grad(rimBounds, const [Color(0xFF34D399), Color(0xFF38BDF8), Color(0xFF3B82F6)])
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.22,
        );

      default:
        final starBounds = Rect.fromCircle(center: center, radius: r * 0.88);
        final path = Path()
          ..moveTo(center.dx, center.dy - r * 0.86)
          ..quadraticBezierTo(center.dx, center.dy, center.dx + r * 0.86, center.dy)
          ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r * 0.86)
          ..quadraticBezierTo(center.dx, center.dy, center.dx - r * 0.86, center.dy)
          ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r * 0.86)
          ..close();
        canvas.drawPath(path.shift(const Offset(0, 1.8)), shadowPaint);
        canvas.drawPath(
          path,
          Paint()..shader = grad(starBounds, const [Color(0xFFF472B6), Color(0xFFA855F7), Color(0xFFFBBF24)]),
        );
        canvas.drawCircle(
          center + Offset(r * 0.48, -r * 0.48),
          r * 0.14,
          Paint()..color = const Color(0xFFFDE047),
        );
    }

    if (selected) {
      final barRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(center.dx, size.height - 1.5), width: r * 0.72, height: 3.0),
        const Radius.circular(2),
      );
      canvas.drawRRect(barRect, Paint()..color = const Color(0xFF38BDF8));
    }
  }

  @override
  bool shouldRepaint(covariant _OsAppIconPainter old) =>
      old.kind != kind || old.colors != colors || old.selected != selected;
}

/// Side navigation rail: visionOS glass capsule floating beside the main spatial window.
class VOrnamentRail extends StatelessWidget {
  final List<VRailItem> items;
  final int active;
  final ValueChanged<int> onSelect;
  final double size;
  final Set<int> dim;
  final Axis direction;
  const VOrnamentRail({
    super.key,
    required this.items,
    required this.active,
    required this.onSelect,
    this.size = 38,
    this.dim = const {},
    this.direction = Axis.vertical,
  });

  String _shortLabel(String s) {
    final lower = s.trim().toLowerCase();
    if (lower == 'conversations') return 'Chats';
    final parts = s.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return s;
    if (lower.startsWith('new ')) return 'New';
    if (lower.startsWith('my ')) return parts.last;
    if (lower.contains('premium')) return 'Premium';
    if (lower.contains('theme')) return 'Themes';
    if (lower.contains('all ')) return 'All';
    return parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final compact = size <= 38;
    final horizontal = direction == Axis.horizontal;
    final iconSize = compact ? (horizontal ? 24.0 : 28.0) : 32.0;
    final entries = <Widget>[
      for (int i = 0; i < items.length; i++) ...[
        if (i > 0) SizedBox(width: horizontal ? 8 : 0, height: horizontal ? 0 : (compact ? 10 : 12)),
        Semantics(
          button: true,
          label: items[i].label,
          child: VPress(
            tooltip: items[i].label,
            onTap: dim.contains(i) ? null : () => onSelect(i),
            child: SizedBox(
              width: compact ? (horizontal ? 46 : 52) : 58,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VOsAppIcon(
                    iconKey: items[i].iconKey,
                    fallbackIcon: items[i].icon,
                    size: iconSize,
                    selected: i == active,
                    dimmed: dim.contains(i),
                  ),
                  SizedBox(height: horizontal ? 3 : 4),
                  Text(
                    _shortLabel(items[i].label),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: VType.caption(
                      color: dim.contains(i)
                          ? const Color(0x59FFFFFF)
                          : (i == active ? VColors.textPrimary : const Color(0xE0FFFFFF)),
                      weight: i == active ? FontWeight.w600 : FontWeight.w500,
                    ).copyWith(
                      fontSize: compact ? (horizontal ? 9.5 : 10.5) : 11.0,
                      shadows: const [
                        Shadow(color: Color(0xAA000000), blurRadius: 4, offset: Offset(0, 1)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ];
    return VGlass(
      material: VMaterial.elevated,
      radius: VRadius.full,
      padding: EdgeInsets.symmetric(
        horizontal: horizontal ? 10 : (compact ? 5 : 7),
        vertical: horizontal ? 5 : (compact ? 8 : 10),
      ),
      child: horizontal
          ? Row(mainAxisSize: MainAxisSize.min, children: entries)
          : Column(mainAxisSize: MainAxisSize.min, children: entries),
    );
  }
}

/// One conversation in a history list: its title on one line and when it was.
class VHistoryRow extends StatelessWidget {
  final String title;
  final String? time;
  final VoidCallback? onTap;
  const VHistoryRow({super.key, required this.title, this.time, this.onTap});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: VType.callout(weight: FontWeight.w500),
              ),
            ),
            if (time != null) ...[
              const SizedBox(width: 10),
              Text(time!, style: VType.caption(color: VColors.textTertiary)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Segmented capsule (CupertinoSlidingSegmentedControl / spatial segmented track).
class VSegmented extends StatelessWidget {
  final List<String> labels;
  final int active;
  final ValueChanged<int> onSelect;
  final bool ornament; // true: floating glass capsule; false: recessed in-window track
  const VSegmented({
    super.key,
    required this.labels,
    required this.active,
    required this.onSelect,
    this.ornament = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!ornament && labels.length >= 2 && labels.length <= 5) {
      final safeActive = active.clamp(0, labels.length - 1);
      return SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<int>(
          groupValue: safeActive,
          backgroundColor: VColors.fillRecessed,
          thumbColor: const Color(0x47FFFFFF),
          padding: const EdgeInsets.all(3),
          onValueChanged: (v) {
            if (v != null) onSelect(v);
          },
          children: {
            for (int i = 0; i < labels.length; i++)
              i: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.callout(
                    color: i == safeActive ? VColors.textPrimary : VColors.textSecondary,
                    weight: i == safeActive ? FontWeight.w600 : FontWeight.w500,
                  ).copyWith(fontSize: 12),
                ),
              ),
          },
        ),
      );
    }

    final row = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < labels.length; i++)
            VPress(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: VMotion.fast,
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == active ? VColors.fillActive : Colors.transparent,
                  borderRadius: BorderRadius.circular(VRadius.full),
                ),
                child: Text(
                  labels[i],
                  style: VType.callout(
                    color: i == active ? VColors.textPrimary : VColors.textSecondary,
                    weight: i == active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (ornament) return VOrnament(padding: const EdgeInsets.all(VSpace.xxs), child: row);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: VColors.fillRecessed, borderRadius: BorderRadius.circular(VRadius.full)),
      child: row,
    );
  }
}

/// Filter chip (capsule).
class VChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? dot;
  const VChip({super.key, required this.label, this.selected = false, this.onTap, this.dot});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
        decoration: BoxDecoration(
          color: selected ? VColors.fillActive : VColors.fillCell,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: selected ? VColors.borderHeavy : VColors.borderLight, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot != null) ...[
              Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: dot)),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: VType.callout(
                color: selected ? VColors.textPrimary : VColors.textSecondary,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recessed capsule search field with stable suffix layout on Flutter Web.
class VSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final double height;
  const VSearchField({super.key, this.controller, required this.hint, this.onChanged, this.height = 36});

  @override
  Widget build(BuildContext context) {
    return VRecessed(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: VSpace.xs),
      child: Row(
        children: [
          const SizedBox(width: 4),
          const Icon(Icons.search_rounded, size: 16, color: VColors.textTertiary),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              cursorColor: VColors.textPrimary,
              style: VType.callout(weight: FontWeight.w400),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: VType.callout(color: VColors.textTertiary, weight: FontWeight.w400),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
              ),
            ),
          ),
          if (controller != null)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller!,
              builder: (_, val, __) {
                final hasText = val.text.isNotEmpty;
                return IgnorePointer(
                  ignoring: !hasText,
                  child: Opacity(
                    opacity: hasText ? 1.0 : 0.0,
                    child: VPress(
                      onTap: () {
                        controller!.clear();
                        onChanged?.call('');
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.cancel_rounded, size: 15, color: VColors.textTertiary),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Grouped list container (account/settings rows).
class VListGroup extends StatelessWidget {
  final List<Widget> children;
  const VListGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: VColors.fillCell, borderRadius: BorderRadius.circular(VRadius.md)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 0.5, thickness: 0.5, indent: VSpace.md, color: VColors.borderLight),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// List row: leading, title, subtitle, trailing / chevron.
class VListRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final String? trailingText;
  final bool chevron;
  final bool selected;
  final VoidCallback? onTap;
  final int subtitleLines;
  final int titleLines;

  const VListRow({
    this.titleLines = 1,
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.trailingText,
    this.chevron = false,
    this.selected = false,
    this.onTap,
    this.subtitleLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: VSpace.md, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? VColors.overlayLight : Colors.transparent,
        borderRadius: BorderRadius.circular(selected ? VRadius.md : 0),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: VSpace.sm)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: VType.body(weight: FontWeight.w500).copyWith(height: VType.normal),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, maxLines: subtitleLines, overflow: TextOverflow.ellipsis, style: VType.footnote()),
                ],
              ],
            ),
          ),
          if (trailingText != null) ...[
            const SizedBox(width: VSpace.xs),
            Text(trailingText!, style: VType.footnote(color: VColors.textTertiary)),
          ],
          if (trailing != null) ...[const SizedBox(width: VSpace.xs), trailing!],
          if (chevron) ...[
            const SizedBox(width: VSpace.xxs),
            const Icon(CupertinoIcons.chevron_right, size: 16, color: VColors.textTertiary),
          ],
        ],
      ),
    );
    return onTap == null ? body : VPress(onTap: onTap, child: body);
  }
}

/// Sidebar menu item: icon in a circle + label; selected = lighter capsule.
class VSidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;
  const VSidebarItem({super.key, required this.icon, required this.label, this.selected = false, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: VSpace.xs),
        decoration: BoxDecoration(
          color: selected ? VColors.overlayLight : Colors.transparent,
          borderRadius: BorderRadius.circular(VRadius.full),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? VColors.fillActive : VColors.fillCell),
              child: Icon(icon, size: 15, color: selected ? VColors.textPrimary : VColors.textSecondary),
            ),
            const SizedBox(width: VSpace.sm),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.callout(
                  color: selected ? VColors.textPrimary : VColors.textSecondary,
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

/// Circle avatar with initials in the model's provider colour.
class VAvatar extends StatelessWidget {
  final String label;
  final Color color;
  final double size;
  const VAvatar({super.key, required this.label, required this.color, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final initials = label.trim().isEmpty
        ? '?'
        : label.trim().split(RegExp(r'\s+')).take(2).map((w) => w.characters.first.toUpperCase()).join();
    final onColor = (color.a >= 0.5 && color.computeLuminance() > 0.45) ? const Color(0xFF14141E) : Colors.white;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      alignment: Alignment.center,
      child: Text(initials, style: VType.caption(color: onColor, weight: FontWeight.w700).copyWith(fontSize: size * 0.36)),
    );
  }
}

/// Media tile: rounded image, title and subtitle beneath (album grid).
class VTile extends StatelessWidget {
  final Widget media;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final double aspect;
  final bool selected;
  const VTile({super.key, required this.media, required this.title, this.subtitle, this.onTap, this.aspect = 1, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: selected ? VColors.overlayLight : Colors.transparent,
          borderRadius: BorderRadius.circular(VRadius.md + 4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: aspect,
              child: ClipRRect(borderRadius: BorderRadius.circular(VRadius.md), child: media),
            ),
            const SizedBox(height: 6),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout(weight: FontWeight.w600)),
            if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption()),
          ],
        ),
      ),
    );
  }
}

/// Kit toggle using CupertinoSwitch styled for spatial glass.
class VToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  const VToggle({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 26,
      child: FittedBox(
        fit: BoxFit.contain,
        child: CupertinoSwitch(
          value: value,
          activeTrackColor: VColors.accentBlue,
          inactiveTrackColor: VColors.overlayDark,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// A bounded glass window with a visionOS header: leading circle, title, trailing circles.
class VWindow extends StatelessWidget {
  final String? title;
  final bool largeTitle;
  final Widget? leading;
  final List<Widget> actions;
  final Widget child;
  final double maxWidth;
  final double? maxHeight;
  final EdgeInsetsGeometry contentPadding;
  final VMaterial material;
  final bool centerTitle;

  const VWindow({
    super.key,
    this.title,
    this.largeTitle = false,
    this.leading,
    this.actions = const [],
    required this.child,
    this.maxWidth = 420,
    this.maxHeight,
    this.contentPadding = const EdgeInsets.fromLTRB(VSpace.md, 0, VSpace.md, VSpace.md),
    this.material = VMaterial.modal,
    this.centerTitle = false,
  });

  @override
  Widget build(BuildContext context) {
    final header = (title != null || leading != null || actions.isNotEmpty)
        ? Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.sm, VSpace.sm, VSpace.xs),
            child: SizedBox(
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (title != null)
                    Positioned.fill(
                      left: centerTitle ? 48 : (leading != null ? 48 : VSpace.xxs),
                      right: centerTitle ? 48 : (actions.length * 42.0),
                      child: Align(
                        alignment: centerTitle ? Alignment.center : Alignment.centerLeft,
                        child: Text(
                          title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: largeTitle ? VType.title() : VType.headline(),
                        ),
                      ),
                    ),
                  if (leading != null) Align(alignment: Alignment.centerLeft, child: leading!),
                  if (actions.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < actions.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            actions[i],
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          )
        : const SizedBox(height: VSpace.md);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight ?? double.infinity),
      child: VGlass(
        material: material,
        radius: VRadius.xl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Flexible(child: Padding(padding: contentPadding, child: child)),
          ],
        ),
      ),
    );
  }
}

/// Alert (Prime Video visionOS): icon, title, message, stacked actions.
class VAlertAction {
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final bool emphasized;
  const VAlertAction(this.label, this.onTap, {this.destructive = false, this.emphasized = false});
}

class VAlert extends StatelessWidget {
  final Widget? icon;
  final String title;
  final String? message;
  final List<VAlertAction> actions;
  const VAlert({super.key, this.icon, required this.title, this.message, required this.actions});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: VGlass(
        material: VMaterial.modal,
        radius: 32,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (icon != null) ...[Center(child: SizedBox(width: 52, height: 52, child: icon!)), const SizedBox(height: 8)],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, textAlign: TextAlign.center, style: VType.title2(color: const Color(0xF5FFFFFF)).copyWith(fontSize: 19, height: 24 / 19)),
                  if (message != null) ...[
                    const SizedBox(height: 2),
                    Text(message!, textAlign: TextAlign.center, style: VType.body(color: VColors.textSecondary).copyWith(height: 20 / 15)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(height: 1, color: const Color(0x1FFFFFFF)),
            const SizedBox(height: 12),
            for (int i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              VPress(
                onTap: actions[i].onTap,
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: actions[i].emphasized ? VColors.fillCell : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    actions[i].label,
                    style: VType.headline(color: actions[i].destructive ? VColors.accentRed : const Color(0xF5FFFFFF)).copyWith(height: 20 / 17),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Section title (window content headings).
class VSectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final bool large;
  const VSectionTitle(this.text, {super.key, this.trailing, this.large = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: large ? VType.title() : VType.title2())),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Scroll view whose content dissolves at its edges.
class VFadeScroll extends StatelessWidget {
  final Widget child;
  final double fade;
  final EdgeInsetsGeometry padding;
  final Axis axis;
  final FadeFocus focus;
  const VFadeScroll({
    super.key,
    required this.child,
    this.fade = 14,
    this.padding = EdgeInsets.zero,
    this.axis = Axis.vertical,
    this.focus = FadeFocus.top,
  });

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      scrollDirection: axis,
      physics: const BouncingScrollPhysics(),
      padding: padding,
      child: child,
    );
    return EdgeFade(fadeHeight: fade, axis: axis, focus: focus, child: scroll);
  }
}

/// Summary text helper for 2-line ticker summaries.
class VOneLine extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const VOneLine({super.key, required this.text, this.style});

  static TextStyle get rowStyle => VType.callout(weight: FontWeight.w500).copyWith(fontSize: 11, height: 15 / 11);

  /// How many characters [maxLines] of [width] hold in the row style.
  static int charsFor(double width, {int maxLines = 2}) {
    const sample = 'Seal leaks and lower the thermostat. Water boils at 100 C at sea level. Yes, with a cold-climate model.';
    final p = TextPainter(text: TextSpan(text: sample, style: rowStyle), maxLines: 1, textDirection: TextDirection.ltr)..layout();
    final per = p.width / sample.length;
    p.dispose();
    return ((width / per) * (maxLines * 0.925)).floor().clamp(90, 135);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style ?? rowStyle,
      ),
    );
  }
}

/// One line of a press menu.
class VMenuItem {
  final IconData? icon;
  final String label;
  final VoidCallback onTap;
  final bool checked;
  final bool apart;
  const VMenuItem(this.icon, this.label, this.onTap, {this.checked = false, this.apart = false});
}

enum VMenuAlign { start, center, end }

class _VMenuLayout extends SingleChildLayoutDelegate {
  final Offset at;
  final VMenuAlign align;
  _VMenuLayout(this.at, this.align);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: math.max(0, constraints.maxWidth - 16), maxHeight: math.max(0, constraints.maxHeight - 16));

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = switch (align) {
      VMenuAlign.start => at.dx,
      VMenuAlign.center => at.dx - child.width / 2,
      VMenuAlign.end => at.dx - child.width,
    };
    final left = x.clamp(8.0, math.max(8.0, size.width - child.width - 8));
    final below = at.dy + 8 + child.height <= size.height - 8;
    final top = below ? at.dy + 8 : (at.dy - child.height - 8).clamp(8.0, math.max(8.0, size.height - child.height - 8));
    return Offset(left.toDouble(), top.toDouble());
  }

  @override
  bool shouldRelayout(covariant _VMenuLayout old) => old.at != at || old.align != align;
}

/// A press menu: a small glass list that opens where it was asked for and closes on a choice or a tap elsewhere.
Future<void> showVMenu(BuildContext context, Offset at, List<VMenuItem> items, {VMenuAlign align = VMenuAlign.center}) {
  final ticks = items.any((it) => it.checked);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: VMotion.fast,
    pageBuilder: (ctx, _, __) => CustomSingleChildLayout(
      delegate: _VMenuLayout(at, align),
      child: Material(
        type: MaterialType.transparency,
        child: VGlass(
          material: VMaterial.modal,
          radius: 16,
          padding: const EdgeInsets.all(6),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final it in items) ...[
                  if (it.apart) const SizedBox(height: 8),
                  VPress(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      it.onTap();
                    },
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: it.checked ? const Color(0x1FFFFFFF) : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        children: [
                          if (it.icon != null) ...[
                            Icon(it.icon, size: 16, color: vHueFor(it.icon!) ?? VColors.textSecondary),
                            const SizedBox(width: 10),
                          ],
                          Text(it.label, maxLines: 1, softWrap: false, style: VType.callout(weight: FontWeight.w500)),
                          if (ticks) ...[
                            const Spacer(),
                            SizedBox(
                              width: 26,
                              child: it.checked
                                  ? const Align(
                                      alignment: Alignment.centerRight,
                                      child: Icon(CupertinoIcons.checkmark_alt, size: 16, color: VColors.textPrimary),
                                    )
                                  : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (ctx, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
}
