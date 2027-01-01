import 'package:material_ui/material_ui.dart';

import '../../models/night_mode.dart';
import '../../theme/shushbaby_theme.dart';

/// Three large, thumb-friendly Night Mode pills (Feed / Diaper / Sleep).
/// Tap activates the preset; long-press saves current settings as that mode's default.
class NightModeBar extends StatelessWidget {
  const NightModeBar({
    super.key,
    required this.activeMode,
    required this.onSelectMode,
    required this.onSaveModeDefault,
  });

  final NightModeType? activeMode;
  final ValueChanged<NightModeType> onSelectMode;
  final ValueChanged<NightModeType> onSaveModeDefault;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: NightModeType.values.map((mode) {
            final isSelected = activeMode == mode;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Semantics(
                  label: '${mode.label} night mode. Tap to activate, long press to save current settings.',
                  selected: isSelected,
                  button: true,
                  child: GestureDetector(
                    onTap: () => onSelectMode(mode),
                    onLongPress: () => onSaveModeDefault(mode),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 60,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? ShushBabyColors.primaryRed.withValues(alpha: 0.28)
                            : ShushBabyColors.cardSurface.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isSelected
                              ? ShushBabyColors.primaryRed
                              : ShushBabyColors.cardBorder,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _iconFor(mode),
                            size: 20,
                            color: isSelected
                                ? ShushBabyColors.textPrimary
                                : ShushBabyColors.textSecondary,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            mode.label,
                            style: TextStyle(
                              color: isSelected
                                  ? ShushBabyColors.textPrimary
                                  : ShushBabyColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        const Text(
          'Long-press a mode to save current light & sound as default',
          style: TextStyle(
            color: ShushBabyColors.textMuted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  IconData _iconFor(NightModeType mode) {
    switch (mode) {
      case NightModeType.feed:
        return Icons.local_drink_outlined;
      case NightModeType.diaper:
        return Icons.light_mode_outlined;
      case NightModeType.sleep:
        return Icons.bedtime_outlined;
    }
  }
}
