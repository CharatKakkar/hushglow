import 'package:material_ui/material_ui.dart';

import '../../models/decibel_reading.dart';
import '../../state/shushbaby_controller.dart';
import '../../theme/shushbaby_theme.dart';

/// On-demand 3-second Crib Decibel Check sheet (PRD FR-4).
/// Strictly dim red/amber palette so checking crib volume never wakes baby.
class DecibelCheckSheet extends StatelessWidget {
  const DecibelCheckSheet({
    super.key,
    required this.controller,
  });

  final ShushBabyController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final reading = controller.lastDecibelReading;
        final checking = controller.isCheckingDecibels;

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ShushBabyColors.cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Crib Decibel Check',
                  style: TextStyle(
                    color: ShushBabyColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hold your phone near the crib mattress for 3 seconds while your sleep sound plays. Mic audio is analyzed in memory only and never saved.',
                  style: TextStyle(
                    color: ShushBabyColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: ShushBabyColors.cardSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: ShushBabyColors.cardBorder),
                  ),
                  child: checking
                      ? const Column(
                          children: [
                            SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: ShushBabyColors.primaryRed,
                              ),
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Listening near crib (3 seconds)...',
                              style: TextStyle(
                                color: ShushBabyColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        )
                      : reading == null
                          ? const Column(
                              children: [
                                Icon(
                                  Icons.hearing_rounded,
                                  size: 32,
                                  color: ShushBabyColors.textSecondary,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Target: 50 dB or lower at the crib',
                                  style: TextStyle(
                                    color: ShushBabyColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Tap below to measure room loudness',
                                  style: TextStyle(
                                    color: ShushBabyColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            )
                          : _ReadingSummary(
                              reading: reading,
                              onApplySafeCap: controller.applyRecommendedSafeCap,
                            ),
                ),
                if (controller.decibelError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    controller.decibelError!,
                    style: const TextStyle(
                      color: ShushBabyColors.cautionTint,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          ShushBabyColors.primaryRed.withValues(alpha: 0.28),
                      foregroundColor: ShushBabyColors.textPrimary,
                      side: const BorderSide(color: ShushBabyColors.primaryRed),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: checking ? null : controller.runCribDecibelCheck,
                    icon: const Icon(Icons.sensors_rounded, size: 20),
                    label: Text(
                      reading == null ? 'Run 3-Second Check' : 'Check Again',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Guidance note: Phone microphones provide approximate dBA readings and are not calibrated medical SPL meters. Always place sound devices across the room, never inside the crib.',
                  style: TextStyle(
                    color: ShushBabyColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReadingSummary extends StatelessWidget {
  const _ReadingSummary({
    required this.reading,
    required this.onApplySafeCap,
  });

  final DecibelReading reading;
  final VoidCallback onApplySafeCap;

  @override
  Widget build(BuildContext context) {
    final badgeColor = switch (reading.zone) {
      DecibelSafetyZone.safe => ShushBabyColors.safeTint,
      DecibelSafetyZone.caution => ShushBabyColors.cautionTint,
      DecibelSafetyZone.tooLoud => ShushBabyColors.dangerTint,
    };

    return Column(
      children: [
        Text(
          '${reading.averageDbA.round()} dB',
          style: TextStyle(
            color: badgeColor,
            fontSize: 40,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          reading.zone.title,
          style: TextStyle(
            color: badgeColor,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          reading.zone.guidance,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: ShushBabyColors.textSecondary,
            fontSize: 13,
          ),
        ),
        if (reading.zone != DecibelSafetyZone.safe) ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: ShushBabyColors.textPrimary,
                side: BorderSide(color: badgeColor),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: onApplySafeCap,
              child: Text(
                'Lower to Safe Level (${(reading.recommendedMaxVolume * 100).round()}% cap)',
              ),
            ),
          ),
        ],
      ],
    );
  }
}
