import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shushbaby/app.dart';
import 'package:shushbaby/models/light_preset.dart';
import 'package:shushbaby/models/night_mode.dart';
import 'package:shushbaby/models/sound_profile.dart';
import 'package:shushbaby/services/audio_engine_service.dart';
import 'package:shushbaby/services/decibel_meter_service.dart';
import 'package:shushbaby/services/device_control_service.dart';
import 'package:shushbaby/services/settings_storage_service.dart';
import 'package:shushbaby/services/tip_jar_service.dart';
import 'package:shushbaby/state/shushbaby_controller.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ShushBaby end-to-end native emulator verification', (tester) async {
    final deviceControl = NativeDeviceControlService();
    final controller = ShushBabyController(
      audioEngine: NativeAudioEngineService(),
      deviceControl: deviceControl,
      decibelMeter: NativeDecibelMeterService(),
      storage: LocalFileSettingsStorage(deviceControl),
      tipJar: NativeTipJarService(),
    );
    addTearDown(controller.dispose);

    await controller.initialize();
    await tester.pumpWidget(ShushBabyApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 500));

    // 1. Cold start: zero-glare canvas, controls hidden
    expect(find.byKey(const Key('nightlight_gesture_canvas')), findsOneWidget);
    expect(controller.controlsVisible, isFalse);

    // 2. Single tap reveals dim controls overlay
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.controlsVisible, isTrue);
    expect(find.text('Feed'), findsOneWidget);
    expect(find.text('Diaper'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);

    // 3. Activate Feed Night Mode (tests native audio + brightness + feed timer)
    await tester.tap(find.text('Feed'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.activeMode, NightModeType.feed);
    expect(controller.lightPreset, LightPreset.warmAmber);
    expect(controller.isPlaying, isTrue);
    expect(find.text('FEED TIMER'), findsOneWidget);

    // 4. Switch to Diaper Night Mode (tests native sound switch + brightness)
    await tester.tap(find.text('Diaper'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.activeMode, NightModeType.diaper);
    expect(controller.lightPreset, LightPreset.deepRed);
    expect(controller.selectedSound, const SoundSelection.builtIn(BuiltInSound.softShush));

    // 5. Open Sound Picker sheet & switch to Brown Noise
    await tester.tap(find.text('Soft Shush'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Brown Noise'), findsAtLeastNWidgets(1));
    await tester.tap(find.text('Brown Noise').last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.selectedSound, const SoundSelection.builtIn(BuiltInSound.brownNoise));
    Navigator.of(tester.element(find.text('Brown Noise').last)).pop();
    await tester.pump(const Duration(milliseconds: 500));

    // 6. Open Crib Decibel Check sheet (verify branding & non-medical disclaimer)
    if (!controller.controlsVisible) {
      await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text('Crib dB'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Crib Decibel Check'), findsOneWidget);
    expect(find.text('Run 3-Second Check'), findsOneWidget);
    Navigator.of(tester.element(find.text('Crib Decibel Check'))).pop();
    await tester.pump(const Duration(milliseconds: 500));

    // 7. Open Record Your Shush sheet (verify ShushBaby copy)
    if (!controller.controlsVisible) {
      await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text('Shush'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Record Your Shush'), findsOneWidget);
    expect(find.textContaining('ShushBaby automatically trims silence'), findsOneWidget);
    Navigator.of(tester.element(find.text('Record Your Shush'))).pop();
    await tester.pump(const Duration(milliseconds: 500));

    // 8. Open Settings & Tip Jar sheet (verify ShushBaby branding & StoreKit/Billing bridge)
    if (!controller.controlsVisible) {
      await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text('Settings'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('SUPPORT SHUSHBABY (OPTIONAL TIP JAR)'), findsOneWidget);
    expect(find.text('Espresso'), findsOneWidget);
    expect(find.text('Latte'), findsOneWidget);
    expect(find.text("Full Night's Sleep"), findsOneWidget);
    Navigator.of(tester.element(find.text('Settings').last)).pop();
    await tester.pump(const Duration(milliseconds: 500));

    // 9. Engage accidental-touch LockOverlay
    if (!controller.controlsVisible) {
      await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text('Lock'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.isLocked, isTrue);
    expect(find.text('Locked • Hold 2s to unlock'), findsOneWidget);

    // 10. Cleanly stop audio playback at end of test
    await controller.unlockScreen();
    await controller.stopAudio();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.isPlaying, isFalse);
  });
}
