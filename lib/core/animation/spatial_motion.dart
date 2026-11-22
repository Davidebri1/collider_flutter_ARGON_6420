import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Spatial motion primitives backed by `flutter_animate`, honoring system
/// reduced-motion settings.
extension SpatialMotionExtensions on Widget {
  Widget animateWindowEntrance(BuildContext context, {Duration delay = Duration.zero}) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      return animate(delay: delay).fadeIn(duration: 160.ms);
    }
    return animate(delay: delay)
        .fadeIn(duration: 240.ms, curve: Curves.easeOutCubic)
        .scaleXY(
          begin: 0.95,
          end: 1.0,
          duration: 300.ms,
          curve: Curves.easeOutCubic,
        )
        .slideY(
          begin: 0.03,
          end: 0.0,
          duration: 240.ms,
          curve: Curves.easeOutCubic,
        );
  }

  Widget animateComposerSummon(BuildContext context) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      return animate().fadeIn(duration: 140.ms);
    }
    return animate()
        .fadeIn(duration: 200.ms, curve: Curves.easeOutCubic)
        .scaleXY(begin: 0.96, end: 1.0, duration: 240.ms, curve: Curves.easeOutCubic)
        .slideY(begin: 0.08, end: 0.0, duration: 220.ms, curve: Curves.easeOutCubic);
  }

  Widget animateStaggeredItem(BuildContext context, int index) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final itemDelay = (index.clamp(0, 10) * 24).ms;
    if (reduced) {
      return animate(delay: itemDelay).fadeIn(duration: 120.ms);
    }
    return animate(delay: itemDelay)
        .fadeIn(duration: 200.ms, curve: Curves.easeOut)
        .slideY(begin: 0.04, end: 0.0, duration: 220.ms, curve: Curves.easeOutCubic);
  }
}
