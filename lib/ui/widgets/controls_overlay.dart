import 'package:material_ui/material_ui.dart';

import '../../models/light_preset.dart';
import '../../state/hushglow_controller.dart';
import '../../theme/hushglow_theme.dart';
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
    required this.onOpenBluetooth,
  });

  final HushGlowController controller;
  final VoidCallback onOpenSoundPicker;
  final VoidCallback onOpenShushRecorder;
  final VoidCallback onOpenDecibelCheck;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenBluetooth;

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
                    _DimActionButton(
                      icon: Icons.lock_outline_rounded,
                      label: 'Lock',
                      onTap: controller.lockScreen,
                    ),
                    const SizedBox(width: 8),
                    _DimActionButton(
                      icon: Icons.sensors_rounded,
                      label: 'Crib dB',
                      onTap: () {
                        controller.hideOverlay();
                        onOpenDecibelCheck();
                      },
                    ),
                    const Spacer(),
                    _DimActionButton(
                      icon: Icons.mic_none_rounded,
                      label: 'Shush',
                      onTap: () {
                        controller.hideOverlay();
                        onOpenShushRecorder();
                      },
                    ),
                    const SizedBox(width: 8),
                    _DimActionButton(
                      icon: Icons.tune_rounded,
                      label: 'Settings',
                      onTap: () {
                        controller.hideOverlay();
                        onOpenSettings();
                      },
                    ),
                  ],
                ),
                const Spacer(),
                // Color preset pills
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: LightPreset.values.map((preset) {
                    final selected = controller.lightPreset == preset;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Semantics(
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
                                  ? HushGlowColors.cardSurface
                                  : HushGlowColors.oledBlack.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: selected
                                    ? HushGlowColors.primaryRed
                                    : HushGlowColors.cardBorder,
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
                                        ? HushGlowColors.oledBlack
                                        : preset.baseColor,
                                    border: Border.all(
                                      color: HushGlowColors.textSecondary,
                                      width: 0.8,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  preset.label,
                                  style: TextStyle(
                                    color: selected
                                        ? HushGlowColors.textPrimary
                                        : HushGlowColors.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                // Sound quick pill (Play/Pause + open sound picker + Bluetooth audio output)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: HushGlowColors.sheetSurface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: HushGlowColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Semantics(
                        label: controller.isPlaying ? 'Pause sleep sound' : 'Play sleep sound',
                        button: true,
                        child: GestureDetector(
                          onTap: () {
                            controller.keepOverlayAlive();
                            controller.togglePlayPause();
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: HushGlowColors.primaryRed.withValues(
                                alpha: controller.isPlaying ? 0.30 : 0.14,
                              ),
                              border: Border.all(color: HushGlowColors.primaryRed),
                            ),
                            child: Icon(
                              controller.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: HushGlowColors.textPrimary,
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
                                  color: HushGlowColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _soundSubtitle(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: HushGlowColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Semantics(
                        label: controller.isBluetoothConnected
                            ? 'Bluetooth audio connected to ${controller.activeAudioDevice.name}'
                            : 'Connect Bluetooth audio device',
                        button: true,
                        child: GestureDetector(
                          key: const Key('bluetooth_output_button'),
                          onTap: () {
                            controller.hideOverlay();
                            onOpenBluetooth();
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: controller.isBluetoothConnected
                                  ? HushGlowColors.primaryRed.withValues(alpha: 0.22)
                                  : HushGlowColors.cardSurface,
                              border: Border.all(
                                color: controller.isBluetoothConnected
                                    ? HushGlowColors.primaryRed
                                    : HushGlowColors.cardBorder,
                              ),
                            ),
                            child: Icon(
                              controller.isBluetoothConnected
                                  ? Icons.bluetooth_connected_rounded
                                  : Icons.bluetooth_rounded,
                              color: controller.isBluetoothConnected
                                  ? HushGlowColors.primaryRed
                                  : HushGlowColors.textSecondary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Choose sound or timer',
                        onPressed: () {
                          controller.hideOverlay();
                          onOpenSoundPicker();
                        },
                        icon: const Icon(
                          Icons.keyboard_arrow_up_rounded,
                          color: HushGlowColors.textSecondary,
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
                  onSaveModeDefault: controller.saveCurrentAsNightModeDefault,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Swipe up/down: light  •  Swipe left/right: volume  •  Double-tap: play/pause',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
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
    final timerPart = rem != null
        ? '${(rem.inSeconds / 60).ceil()}m left'
        : controller.sleepTimer.label;
    if (controller.isBluetoothConnected) {
      return '$vol • $timerPart • ${controller.activeAudioDevice.name}';
    }
    return '$vol • $timerPart';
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
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: HushGlowColors.sheetSurface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: HushGlowColors.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: HushGlowColors.textPrimary),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: HushGlowColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
