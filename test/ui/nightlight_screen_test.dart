import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shushbaby/app.dart';
import 'package:shushbaby/services/audio_engine_service.dart';
import 'package:shushbaby/services/decibel_meter_service.dart';
import 'package:shushbaby/services/device_control_service.dart';
import 'package:shushbaby/services/settings_storage_service.dart';
import 'package:shushbaby/services/tip_jar_service.dart';
import 'package:shushbaby/state/shushbaby_controller.dart';

ShushBabyController _buildTestController() {
  return ShushBabyController(
    audioEngine: NativeAudioEngineService(),
    deviceControl: NativeDeviceControlService(),
    decibelMeter: NativeDecibelMeterService(),
    storage: MemorySettingsStorage(),
    tipJar: NativeTipJarService(),
  );
}

void main() {
  testWidgets('launches zero-glare canvas, activates Feed Mode', (tester) async {
    final controller = _buildTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(ShushBabyApp(controller: controller));
    expect(find.byKey(const Key('nightlight_gesture_canvas')), findsOneWidget);
    // Controls are visible from launch while unlocked (hidden only when locked).
    expect(controller.controlsVisible, isTrue);
    await tester.pump(const Duration(seconds: 10));
    expect(controller.controlsVisible, isTrue);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Feed'), findsOneWidget);
    expect(find.text('Diaper'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);

    // Tap Feed Night Mode -> displays Feed Timer
    await tester.tap(find.text('Feed'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('FEED TIMER'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('opens Crib Decibel Check, Record Shush, and Settings Tip Jar sheets', (tester) async {
    final controller = _buildTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(ShushBabyApp(controller: controller));
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));

    // Open Crib Decibel Check
    await tester.tap(find.text('Crib dB'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Crib Decibel Check'), findsOneWidget);
    expect(find.text('Run 3-Second Check'), findsOneWidget);
    Navigator.of(tester.element(find.text('Crib Decibel Check'))).pop();
    await tester.pump(const Duration(milliseconds: 400));

    // Open Record Your Shush sheet
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Shush'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Record Your Shush'), findsOneWidget);
    expect(find.text('Hold to Record'), findsOneWidget);
    Navigator.of(tester.element(find.text('Record Your Shush'))).pop();
    await tester.pump(const Duration(milliseconds: 400));

    // Open Settings & Optional Tip Jar
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Settings'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Safe Volume Cap'), findsOneWidget);
    expect(find.text('Espresso'), findsOneWidget);
    expect(find.text('Latte'), findsOneWidget);
  });

  testWidgets('Lock button engages accidental-touch LockOverlay', (tester) async {
    final controller = _buildTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(ShushBabyApp(controller: controller));
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Lock'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.isLocked, isTrue);
    expect(find.text('Locked • Hold 2s to unlock'), findsOneWidget);
  });

  testWidgets('Sound picker exposes expanded categories and custom sound mix creator', (tester) async {
    final controller = _buildTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(ShushBabyApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 300));

    // Open Sound Picker by tapping current sound label
    await tester.tap(find.text('Brown Noise'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Sleep Sound'), findsOneWidget);
    expect(find.text('Import File'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Mix 2 Sounds'), findsOneWidget);
    expect(find.text('Green Noise'), findsOneWidget);

    // Filter to Home & Travel category and verify new sounds appear
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Car Ride'), findsOneWidget);
    expect(find.text('Train Ride'), findsOneWidget);
    expect(find.text('Washing Machine'), findsOneWidget);

    // Switch to My Sounds and open Mix 2 Sounds sheet
    await tester.tap(find.text('My Sounds'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Mix 2 Sounds'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Create Sound Mix'), findsOneWidget);
    await tester.tap(find.text('Save & Play Mix'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(controller.customMixes.length, 1);
    expect(controller.selectedSound.isCustomMix, isTrue);
    expect(controller.isPlaying, isTrue);
  });
}
