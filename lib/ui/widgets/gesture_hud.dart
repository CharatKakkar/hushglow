import 'package:material_ui/material_ui.dart';

import '../../state/hushglow_controller.dart';
import '../../theme/hushglow_theme.dart';

/// Subtle, low-contrast red pill that appears briefly during full-screen
/// brightness/volume drags or mode saves, then fades out automatically.
class GestureHud extends StatelessWidget {
  const GestureHud({
    super.key,
    required this.kind,
    required this.label,
    required this.progress,
  });

  final GestureHudKind? kind;
  final String label;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final visible = kind != null && label.isNotEmpty;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 220),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: HushGlowColors.sheetSurface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: HushGlowColors.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _iconFor(kind),
                    size: 18,
                    color: HushGlowColors.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: const TextStyle(
                      color: HushGlowColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (progress != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: 150,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: HushGlowColors.cardBorder,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        HushGlowColors.primaryRed,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(GestureHudKind? kind) {
    switch (kind) {
      case GestureHudKind.brightness:
        return Icons.wb_twilight_rounded;
      case GestureHudKind.volume:
        return Icons.volume_up_rounded;
      case GestureHudKind.modeSaved:
        return Icons.check_circle_outline_rounded;
      case GestureHudKind.audioOutput:
        return Icons.bluetooth_audio_rounded;
      case GestureHudKind.soundStatus:
      case null:
        return Icons.graphic_eq_rounded;
    }
  }
}
