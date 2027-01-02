import 'package:material_ui/material_ui.dart';

import '../../models/light_preset.dart';
import '../../models/night_mode.dart';
import '../../state/shushbaby_controller.dart';
import '../../theme/shushbaby_theme.dart';
import 'night_mode_bar.dart';

/// Ultra-dim, auto-hiding overlay (5s timeout) shown when the parent taps the screen.
class ControlsOverlay extends StatelessWidget {
  const ControlsOverlay({
    super.key,
    required this.controller,
    required this.onOpenSoundPicker,
    required this.onOpenShushRecorder,
    required this.onOpenDecibelCheck,
    required this.onOpenSettings,
    required this.onOpenSaveToMode,
  });

  final ShushBabyController controller;
  final VoidCallback onOpenSoundPicker;
  final VoidCallback onOpenShushRecorder;
  final VoidCallback onOpenDecibelCheck;
  final VoidCallback onOpenSettings;
  final void Function(NightModeType mode) onOpenSaveToMode;

  @override
  Widget build(BuildContext context) {
    final visible = controller.controlsVisible && !controller.isLocked;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 240),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              children: [
                // Top action row: Lock, Crib Decibel Check, Record Shush, Settings
                Row(
                  children: [
                    Expanded(
                      child: _DimActionButton(
                        icon: Icons.lock_outline_rounded,
                        label: 'Lock',
                        onTap: controller.lockScreen,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _DimActionButton(
                        icon: Icons.sensors_rounded,
                        label: 'Crib dB',
                        onTap: () {
                          controller.hideOverlay();
                          onOpenDecibelCheck();
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _DimActionButton(
                        icon: Icons.mic_none_rounded,
                        label: 'Shush',
                        onTap: () {
                          controller.hideOverlay();
                          onOpenShushRecorder();
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _DimActionButton(
                        icon: Icons.tune_rounded,
                        label: 'Settings',
                        onTap: () {
                          controller.hideOverlay();
                          onOpenSettings();
                        },
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                // Color preset pills
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: LightPreset.values.map((preset) {
                    final selected = controller.lightPreset == preset;
                    return Semantics(
                      label: '${preset.label} light preset',
                      selected: selected,
                      button: true,
                      child: GestureDetector(
                        onTap: () => controller.setLightPreset(preset),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? ShushBabyColors.cardSurface
                                : ShushBabyColors.oledBlack.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected
                                  ? ShushBabyColors.primaryRed
                                  : ShushBabyColors.cardBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: preset == LightPreset.blackout
                                      ? ShushBabyColors.oledBlack
                                      : preset.baseColor,
                                  border: Border.all(
                                    color: ShushBabyColors.textSecondary,
                                    width: 0.8,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                preset.label,
                                style: TextStyle(
                                  color: selected
                                      ? ShushBabyColors.textPrimary
                                      : ShushBabyColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                // Sound quick pill (Play/Pause + open sound picker)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: ShushBabyColors.sheetSurface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ShushBabyColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Semantics(
                        label: controller.isPlaying ? 'Pause sleep sound' : 'Play sleep sound',
                        button: true,
                        child: GestureDetector(
                          onTap: () {
                            controller.togglePlayPause();
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: ShushBabyColors.primaryRed.withValues(
                                alpha: controller.isPlaying ? 0.30 : 0.14,
                              ),
                              border: Border.all(color: ShushBabyColors.primaryRed),
                            ),
                            child: Icon(
                              controller.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: ShushBabyColors.textPrimary,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            controller.hideOverlay();
                            onOpenSoundPicker();
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                controller.activeSoundLabel,
                                style: const TextStyle(
                                  color: ShushBabyColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _soundSubtitle(),
                                style: const TextStyle(
                                  color: ShushBabyColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Choose sound or timer',
                        onPressed: () {
                          controller.hideOverlay();
                          onOpenSoundPicker();
                        },
                        icon: const Icon(
                          Icons.keyboard_arrow_up_rounded,
                          color: ShushBabyColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // 3 Context-Based Night Modes
                NightModeBar(
                  activeMode: controller.activeMode,
                  onSelectMode: controller.activateNightMode,
                  onSaveModeDefault: onOpenSaveToMode,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Swipe up/down: light  •  Swipe left/right: volume  •  Double-tap: play/pause',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ShushBabyColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _soundSubtitle() {
    final vol = '${(controller.volume * 100).round()}% vol';
    final rem = controller.sleepTimeRemaining;
    if (rem != null) {
      final mins = (rem.inSeconds / 60).ceil();
      return '$vol • ${mins}m left';
    }
    return '$vol • ${controller.sleepTimer.label}';
  }
}

class _DimActionButton extends StatelessWidget {
  const _DimActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: ShushBabyColors.sheetSurface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ShushBabyColors.cardBorder),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: ShushBabyColors.textPrimary),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    maxLines: 1,
                    style: const TextStyle(
                      color: ShushBabyColors.textPrimary,
                      fontSize: 12,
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
  }
}
