import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hushglow/app.dart';
import 'package:hushglow/services/audio_engine_service.dart';
import 'package:hushglow/services/decibel_meter_service.dart';
import 'package:hushglow/services/device_control_service.dart';
import 'package:hushglow/services/settings_storage_service.dart';
import 'package:hushglow/services/tip_jar_service.dart';
import 'package:hushglow/state/hushglow_controller.dart';

HushGlowController _buildTestController() {
  return HushGlowController(
    audioEngine: NativeAudioEngineService(),
    deviceControl: NativeDeviceControlService(),
    decibelMeter: NativeDecibelMeterService(),
    storage: MemorySettingsStorage(),
    tipJar: NativeTipJarService(),
  );
}

void main() {
  testWidgets('launches zero-glare canvas, reveals controls on tap, activates Feed Mode', (tester) async {
    final controller = _buildTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(HushGlowApp(controller: controller));
    expect(find.byKey(const Key('nightlight_gesture_canvas')), findsOneWidget);
    expect(controller.controlsVisible, isFalse);

    // Single tap reveals dim controls overlay
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.controlsVisible, isTrue);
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

    await tester.pumpWidget(HushGlowApp(controller: controller));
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

    await tester.pumpWidget(HushGlowApp(controller: controller));
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Lock'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.isLocked, isTrue);
    expect(find.text('Locked • Hold 2s to unlock'), findsOneWidget);
  });

  testWidgets('opens Bluetooth & Audio sheet from overlay quick pill and Settings', (tester) async {
    final controller = _buildTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(HushGlowApp(controller: controller));
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));

    // Tap Bluetooth quick button in sound pill
    await tester.tap(find.byKey(const Key('bluetooth_output_button')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bluetooth & Audio'), findsOneWidget);
    expect(find.text('Connect Bluetooth Device'), findsOneWidget);
    expect(find.text('Bluetooth Settings'), findsOneWidget);
    expect(find.text('Phone Speaker'), findsWidgets);

    Navigator.of(tester.element(find.text('Bluetooth & Audio'))).pop();
    await tester.pump(const Duration(milliseconds: 400));

    // Open Settings and verify Bluetooth Audio Device entry opens the sheet
    await tester.tap(find.byKey(const Key('nightlight_gesture_canvas')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bluetooth Audio Device'), findsOneWidget);

    await tester.tap(find.text('Bluetooth Audio Device'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bluetooth & Audio'), findsOneWidget);
  });
}
