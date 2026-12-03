import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';

/// REQ-12 Permanent 3-Icon Bottom Dock — styled to match the Side Nav Rail's
/// elevated glass capsule, circular button geometry, spacing, and emissive polish.
/// Uses full-colored solid Material icons in sensible order: Chat / Home, Apps, Settings (Gear).
class PermanentNavBar extends StatelessWidget {
  final bool isComposerSummoned;
  final VoidCallback onToggleComposer;
  final VoidCallback onHome;
  final VoidCallback onApps;
  final VoidCallback onSettings;
  final String? activeDrawer;

  const PermanentNavBar({
    super.key,
    required this.isComposerSummoned,
    required this.onToggleComposer,
    required this.onHome,
    required this.onApps,
    required this.onSettings,
    this.activeDrawer,
  });

  Widget _item({
    required String iconKey,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required bool compact,
  }) {
    final btnSize = compact ? 34.0 : 38.0;
    return Semantics(
      button: true,
      label: label,
      child: VPress(
        onTap: onTap,
        tooltip: label,
        child: AnimatedScale(
          scale: selected ? 1.06 : 1.0,
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          child: VOsAppIcon(
            iconKey: iconKey,
            fallbackIcon: icon,
            size: btnSize,
            selected: selected,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 768;
    return GestureDetector(
      onVerticalDragEnd: (details) {
        final velocity = details.primaryVelocity;
        if (velocity == null) return;
        if (velocity < -200 && !isComposerSummoned) {
          onToggleComposer();
        } else if (velocity > 200 && isComposerSummoned) {
          onToggleComposer();
        }
      },
      child: VGlass(
        material: VMaterial.elevated,
        radius: VRadius.full,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 13 : 15,
          vertical: compact ? 7 : 8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _item(
              iconKey: 'home',
              icon: Icons.home_rounded,
              label: 'Home',
              selected: (activeDrawer == null && !isComposerSummoned) || isComposerSummoned,
              onTap: onHome,
              compact: compact,
            ),
            SizedBox(width: compact ? 14 : 16),
            _item(
              iconKey: 'apps',
              icon: Icons.grid_view_rounded,
              label: 'Apps',
              selected: activeDrawer == 'apps',
              onTap: onApps,
              compact: compact,
            ),
            SizedBox(width: compact ? 14 : 16),
            _item(
              iconKey: 'settings',
              icon: Icons.settings_rounded,
              label: 'Settings',
              selected: activeDrawer == 'settings',
              onTap: onSettings,
              compact: compact,
            ),
          ],
        ),
      ),
    );
  }
}
