import 'package:material_ui/material_ui.dart';

import '../../models/sleep_timer.dart';
import '../../models/sound_profile.dart';
import '../../state/hushglow_controller.dart';
import '../../theme/hushglow_theme.dart';

/// Dim bottom sheet for choosing synthesized sounds, saved Custom Shush slots,
/// and the sleep fade-out timer.
class SoundPickerSheet extends StatelessWidget {
  const SoundPickerSheet({
    super.key,
    required this.controller,
    required this.onOpenShushRecorder,
    this.onOpenBluetooth,
  });

  final HushGlowController controller;
  final VoidCallback onOpenShushRecorder;
  final VoidCallback? onOpenBluetooth;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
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
                      color: HushGlowColors.cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text(
                      'Sleep Sound',
                      style: TextStyle(
                        color: HushGlowColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onOpenShushRecorder();
                      },
                      icon: const Icon(
                        Icons.mic_none_rounded,
                        size: 18,
                        color: HushGlowColors.primaryRed,
                      ),
                      label: const Text(
                        'Record Shush',
                        style: TextStyle(
                          color: HushGlowColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...BuiltInSound.values.map((sound) {
                  final selection = SoundSelection.builtIn(sound);
                  final isSelected = controller.selectedSound == selection;
                  return _SoundTile(
                    title: sound.label,
                    subtitle: sound.subtitle,
                    selected: isSelected,
                    onTap: () => controller.selectSound(selection),
                  );
                }),
                const SizedBox(height: 12),
                const Text(
                  'MY RECORDED SHUSH (ON-DEVICE)',
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ...controller.shushSlots.map((slot) {
                  final selection = SoundSelection.customShush(slot.slotId);
                  final isSelected = controller.selectedSound == selection;
                  return _SoundTile(
                    title: slot.label,
                    subtitle: slot.hasRecording
                        ? '${slot.durationSeconds.toStringAsFixed(1)}s seamless loop${slot.blendWithBrownNoise ? ' + brown noise' : ''}'
                        : 'Empty — tap Record Shush to capture',
                    selected: isSelected,
                    enabled: slot.hasRecording,
                    onTap: slot.hasRecording
                        ? () => controller.selectSound(selection)
                        : () {
                            Navigator.of(context).pop();
                            onOpenShushRecorder();
                          },
                  );
                }),
                const SizedBox(height: 16),
                const Text(
                  'SLEEP FADE TIMER (5-MIN GRADUAL FADE)',
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: SleepTimerPreset.values.map((preset) {
                    final selected = controller.sleepTimer == preset;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () => controller.setSleepTimer(preset),
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected
                                  ? HushGlowColors.primaryRed.withValues(alpha: 0.28)
                                  : HushGlowColors.cardSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? HushGlowColors.primaryRed
                                    : HushGlowColors.cardBorder,
                              ),
                            ),
                            child: Text(
                              preset.label,
                              style: TextStyle(
                                color: selected
                                    ? HushGlowColors.textPrimary
                                    : HushGlowColors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (onOpenBluetooth != null) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'AUDIO OUTPUT',
                    style: TextStyle(
                      color: HushGlowColors.textMuted,
                      fontSize: 11,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenBluetooth!();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: controller.isBluetoothConnected
                            ? HushGlowColors.primaryRed.withValues(alpha: 0.16)
                            : HushGlowColors.cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: controller.isBluetoothConnected
                              ? HushGlowColors.primaryRed
                              : HushGlowColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            controller.isBluetoothConnected
                                ? Icons.bluetooth_connected_rounded
                                : Icons.bluetooth_rounded,
                            size: 20,
                            color: controller.isBluetoothConnected
                                ? HushGlowColors.primaryRed
                                : HushGlowColors.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  controller.activeAudioDevice.name,
                                  style: const TextStyle(
                                    color: HushGlowColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  controller.isBluetoothConnected
                                      ? 'Connected via Bluetooth • Tap to switch'
                                      : 'Tap to connect a Bluetooth speaker',
                                  style: const TextStyle(
                                    color: HushGlowColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: HushGlowColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SoundTile extends StatelessWidget {
  const _SoundTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? HushGlowColors.primaryRed.withValues(alpha: 0.22)
                : HushGlowColors.cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? HushGlowColors.primaryRed
                  : HushGlowColors.cardBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.graphic_eq_rounded
                    : (enabled
                        ? Icons.music_note_outlined
                        : Icons.mic_none_rounded),
                size: 20,
                color: selected
                    ? HushGlowColors.primaryRed
                    : HushGlowColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: enabled
                            ? HushGlowColors.textPrimary
                            : HushGlowColors.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: HushGlowColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: HushGlowColors.primaryRed,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
