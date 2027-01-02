import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/custom_sound_mix.dart';
import '../models/night_mode.dart';
import '../state/shushbaby_controller.dart';
import '../theme/shushbaby_theme.dart';
import 'widgets/controls_overlay.dart';
import 'widgets/custom_mix_sheet.dart';
import 'widgets/decibel_check_sheet.dart';
import 'widgets/feed_timer_display.dart';
import 'widgets/gesture_hud.dart';
import 'widgets/lock_overlay.dart';
import 'widgets/save_to_mode_sheet.dart';
import 'widgets/settings_tip_sheet.dart';
import 'widgets/shush_recorder_sheet.dart';
import 'widgets/sound_picker_sheet.dart';

/// Primary full-screen gesture canvas for ShushBaby (PRD FR-1).
/// Launches immediately into deep red with zero white flash and zero modals.
class NightlightScreen extends StatefulWidget {
  const NightlightScreen({
    super.key,
    required this.controller,
  });

  final ShushBabyController controller;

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
    if (state == AppLifecycleState.paused) {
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
      backgroundColor: ShushBabyColors.sheetSurface,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => child,
    );
  }

  void _openSoundPicker() {
    _openSheet(
      SoundPickerSheet(
        controller: widget.controller,
        onOpenShushRecorder: _openShushRecorder,
        onOpenSaveToMode: _openSaveToMode,
        onOpenCustomMix: _openCustomMix,
      ),
    );
  }

  void _openCustomMix(CustomSoundMix? existing) {
    _openSheet(
      CustomMixSheet(
        controller: widget.controller,
        existingMix: existing,
      ),
    );
  }

  void _openSaveToMode([NightModeType? mode]) {
    _openSheet(SaveToModeSheet(controller: widget.controller, initialMode: mode));
  }

  void _openShushRecorder() {
    _openSheet(ShushRecorderSheet(controller: widget.controller));
  }

  void _openDecibelCheck() {
    _openSheet(DecibelCheckSheet(controller: widget.controller));
  }

  void _openSettings() {
    _openSheet(SettingsTipSheet(controller: widget.controller));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ShushBabyColors.oledBlack,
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
                    'ShushBaby nightlight canvas. Double tap to toggle sound, drag up or down for brightness, drag left or right for volume.',
                child: GestureDetector(
                  key: const Key('nightlight_gesture_canvas'),
                  behavior: HitTestBehavior.opaque,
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
                Align(
                  // Sit in the empty space between the top buttons and the
                  // light-preset pills so the always-visible controls never overlap it.
                  alignment: const Alignment(0, -0.42),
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

              // Dim Controls Overlay (hidden only while locked)
              ControlsOverlay(
                controller: ctrl,
                onOpenSoundPicker: _openSoundPicker,
                onOpenShushRecorder: _openShushRecorder,
                onOpenDecibelCheck: _openDecibelCheck,
                onOpenSettings: _openSettings,
                onOpenSaveToMode: _openSaveToMode,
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
