import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'services/audio_engine_service.dart';
import 'services/bluetooth_audio_service.dart';
import 'services/decibel_meter_service.dart';
import 'services/device_control_service.dart';
import 'services/settings_storage_service.dart';
import 'services/tip_jar_service.dart';
import 'state/hushglow_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep status/navigation bars unobtrusive and dark for 3 a.m. usage.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF000000),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final deviceControl = NativeDeviceControlService();
  final controller = HushGlowController(
    audioEngine: NativeAudioEngineService(),
    deviceControl: deviceControl,
    decibelMeter: NativeDecibelMeterService(),
    storage: LocalFileSettingsStorage(deviceControl),
    tipJar: NativeTipJarService(),
    bluetoothAudio: NativeBluetoothAudioService(),
  );

  await controller.initialize();
  runApp(HushGlowApp(controller: controller));
}
