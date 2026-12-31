import 'package:material_ui/material_ui.dart';

import '../../theme/shushbaby_theme.dart';

/// Ultra-dim elapsed feed timer shown in Feed Night Mode (PRD FR-2).
/// Readable from across a dark nursery; tap to reset to 00:00.
class FeedTimerDisplay extends StatelessWidget {
  const FeedTimerDisplay({
    super.key,
    required this.elapsed,
    required this.onReset,
  });

  final Duration elapsed;
  final VoidCallback onReset;

  String get _formatted {
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Feed elapsed time $_formatted. Tap to reset.',
      button: true,
      child: GestureDetector(
        onTap: onReset,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: ShushBabyColors.oledBlack.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: ShushBabyColors.softAmber.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'FEED TIMER',
                style: TextStyle(
                  color: ShushBabyColors.textSecondary,
                  fontSize: 11,
                  letterSpacing: 2.0,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatted,
                style: const TextStyle(
                  color: ShushBabyColors.textPrimary,
                  fontSize: 48,
                  fontWeight: FontWeight.w300,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Tap to reset',
                style: TextStyle(
                  color: ShushBabyColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
