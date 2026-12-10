// Made by mavis (2026-12-03). Dave, 30 Nov: "Every move between a ticker cluster, a
// model conversation, the market and settings is a cut." A cut is not motion. This
// flies the element the person tapped to the place the surface lands, so the surface
// grows out of the tap instead of appearing beside it.
import 'dart:async';

import 'package:flutter/widgets.dart';

class SharedFlight {
  SharedFlight._();

  /// Flies a glass card from [from] (global rect) to wherever [toKey] lands once the
  /// next frame has built it. Draws nothing when either end cannot be measured.
  static void fly(
    BuildContext context, {
    required Rect from,
    required GlobalKey toKey,
    required Color tint,
    Duration duration = const Duration(milliseconds: 320),
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null || from.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = toKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return;
      final to = box.localToGlobal(Offset.zero) & box.size;
      if (to.isEmpty) return;
      late final OverlayEntry entry;
      entry = OverlayEntry(
        builder: (ctx) => TweenAnimationBuilder<Rect>(
          tween: Tween<Rect>(begin: from, end: to),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (ctx, rect, child) => Positioned.fromRect(
            rect: rect,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: Color.alphaBlend(tint.withValues(alpha: 0.22), const Color(0x40121622)),
                    border: Border.all(color: tint.withValues(alpha: 0.65), width: 0.8),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      overlay.insert(entry);
      Timer(duration + const Duration(milliseconds: 60), () {
        if (entry.mounted) entry.remove();
      });
    });
  }
}
