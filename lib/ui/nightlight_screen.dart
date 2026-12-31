import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../state/hushglow_controller.dart';
import '../theme/hushglow_theme.dart';
import 'widgets/bluetooth_audio_sheet.dart';
import 'widgets/controls_overlay.dart';
import 'widgets/decibel_check_sheet.dart';
import 'widgets/feed_timer_display.dart';
import 'widgets/gesture_hud.dart';
import 'widgets/lock_overlay.dart';
import 'widgets/settings_tip_sheet.dart';
import 'widgets/shush_recorder_sheet.dart';
import 'widgets/sound_picker_sheet.dart';

/// Primary full-screen gesture canvas for HushGlow (PRD FR-1).
/// Launches immediately into deep red with zero white flash and zero modals.
class NightlightScreen extends StatefulWidget {
  const NightlightScreen({
    super.key,
    required this.controller,
  });

  final HushGlowController controller;

  @override
  State<NightlightScreen> createState() => _NightlightScreenState();
}

class _NightlightScreenState extends State<NightlightScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _candlePulseController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _candlePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      widget.controller.handleAppLifecycleBackground();
    } else if (state == AppLifecycleState.resumed) {
      widget.controller.handleAppLifecycleResume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _candlePulseController.dispose();
    super.dispose();
  }

  void _openSheet(Widget child) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HushGlowColors.sheetSurface,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => child,
    );
  }

  void _openSoundPicker() {
    _openSheet(
      SoundPickerSheet(
        controller: widget.controller,
        onOpenShushRecorder: _openShushRecorder,
        onOpenBluetooth: _openBluetoothAudio,
      ),
    );
  }

  void _openShushRecorder() {
    _openSheet(ShushRecorderSheet(controller: widget.controller));
  }

  void _openDecibelCheck() {
    _openSheet(DecibelCheckSheet(controller: widget.controller));
  }

  void _openBluetoothAudio() {
    _openSheet(BluetoothAudioSheet(controller: widget.controller));
  }

  void _openSettings() {
    _openSheet(
      SettingsTipSheet(
        controller: widget.controller,
        onOpenBluetooth: _openBluetoothAudio,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HushGlowColors.oledBlack,
      body: AnimatedBuilder(
        animation: Listenable.merge([widget.controller, _candlePulseController]),
        builder: (context, _) {
          final ctrl = widget.controller;
          final pulse = ctrl.lightPreset.hasBreathingPulse
              ? 0.90 + 0.10 * math.sin(_candlePulseController.value * 2 * math.pi)
              : 1.0;
          final bgColor = ctrl.lightPreset.resolveColor(
            ctrl.brightness,
            pulseFactor: pulse,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              // Primary zero-glare full-screen gesture canvas
              Semantics(
                label:
                    'HushGlow nightlight canvas. Tap for controls, double tap to toggle sound, drag up or down for brightness, drag left or right for volume.',
                child: GestureDetector(
                  key: const Key('nightlight_gesture_canvas'),
                  behavior: HitTestBehavior.opaque,
                  onTap: ctrl.handleSingleTap,
                  onDoubleTap: ctrl.togglePlayPause,
                  onVerticalDragUpdate: (details) {
                    final height = MediaQuery.sizeOf(context).height;
                    final delta = -details.delta.dy / math.max(300.0, height * 0.75);
                    ctrl.adjustBrightnessByDelta(delta);
                  },
                  onHorizontalDragUpdate: (details) {
                    final width = MediaQuery.sizeOf(context).width;
                    final delta = details.delta.dx / math.max(240.0, width * 0.75);
                    ctrl.adjustVolumeByDelta(delta);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    color: bgColor,
                  ),
                ),
              ),

              // Ultra-dim Feed Timer when Feed Night Mode is active
              if (ctrl.feedTimerVisible)
                Center(
                  child: FeedTimerDisplay(
                    elapsed: ctrl.feedElapsed,
                    onReset: ctrl.resetFeedTimer,
                  ),
                ),

              // Transient Gesture HUD pill
              Positioned(
                top: MediaQuery.paddingOf(context).top + 74,
                left: 0,
                right: 0,
                child: Center(
                  child: GestureHud(
                    kind: ctrl.hudKind,
                    label: ctrl.hudLabel,
                    progress: ctrl.hudProgress,
                  ),
                ),
              ),

              // Auto-hiding dim Controls Overlay
              ControlsOverlay(
                controller: ctrl,
                onOpenSoundPicker: _openSoundPicker,
                onOpenShushRecorder: _openShushRecorder,
                onOpenDecibelCheck: _openDecibelCheck,
                onOpenSettings: _openSettings,
                onOpenBluetooth: _openBluetoothAudio,
              ),

              // Accidental-touch Lock Overlay (2s hold-to-unlock)
              if (ctrl.isLocked)
                LockOverlay(onUnlock: ctrl.unlockScreen),
            ],
          );
        },
      ),
    );
  }
}
