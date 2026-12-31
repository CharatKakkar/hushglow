import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hushglow/models/bluetooth_audio_device.dart';
import 'package:hushglow/models/decibel_reading.dart';
import 'package:hushglow/models/light_preset.dart';
import 'package:hushglow/models/night_mode.dart';
import 'package:hushglow/models/sound_profile.dart';
import 'package:hushglow/models/tip_tier.dart';
import 'package:hushglow/services/audio_engine_service.dart';
import 'package:hushglow/services/bluetooth_audio_service.dart';
import 'package:hushglow/services/decibel_meter_service.dart';
import 'package:hushglow/services/device_control_service.dart';
import 'package:hushglow/services/settings_storage_service.dart';
import 'package:hushglow/services/tip_jar_service.dart';
import 'package:hushglow/state/hushglow_controller.dart';

class FakeAudioEngine implements AudioEngineService {
  SoundSelection? lastSound;
  double lastVolume = 0;
  bool playing = false;
  bool lastBlendBrown = false;
  String? lastCustomPath;
  bool recordAllowed = true;

  @override
  Future<void> startSound({
    required SoundSelection sound,
    required double volume,
    int fadeMs = 1800,
    String? customFilePath,
    bool blendBrownNoise = false,
  }) async {
    playing = true;
    lastSound = sound;
    lastVolume = volume;
    lastCustomPath = customFilePath;
    lastBlendBrown = blendBrownNoise;
  }

  @override
  Future<void> stopSound({int fadeMs = 1800}) async {
    playing = false;
  }

  @override
  Future<void> setVolume({required double volume, int fadeMs = 120}) async {
    lastVolume = volume;
  }

  @override
  Future<void> switchSound({
    required SoundSelection sound,
    required double volume,
    int crossfadeMs = 1500,
    String? customFilePath,
    bool blendBrownNoise = false,
  }) async {
    lastSound = sound;
    lastVolume = volume;
    lastCustomPath = customFilePath;
    lastBlendBrown = blendBrownNoise;
  }

  @override
  Future<bool> startShushRecording({required String slotId}) async => recordAllowed;

  @override
  Future<RecordedShushResult?> stopShushRecording({required String slotId}) async {
    return RecordedShushResult(
      filePath: '/local/$slotId.wav',
      durationSeconds: 4.8,
    );
  }

  @override
  Future<void> deleteShushRecording({required String slotId, String? filePath}) async {}
}

class FakeDeviceControl implements DeviceControlService {
  double? lastBrightness;
  bool wakeLock = false;
  bool restored = false;

  @override
  Future<double?> getSystemBrightness() async => 0.5;

  @override
  Future<void> setScreenBrightness(double brightness) async {
    lastBrightness = brightness;
  }

  @override
  Future<void> restoreSystemBrightness() async {
    restored = true;
  }

  @override
  Future<void> setWakeLock(bool enabled) async {
    wakeLock = enabled;
  }

  @override
  Future<void> hapticTick() async {}

  @override
  Future<void> hapticConfirm() async {}

  @override
  Future<String?> getAppDataDirectory() async => null;
}

class FakeDecibelMeter implements DecibelMeterService {
  DecibelCheckResult nextResult = DecibelCheckResult(
    reading: DecibelReading(
      averageDbA: 64.0,
      peakDbA: 67.0,
      zone: DecibelSafetyZone.tooLoud,
      recommendedMaxVolume: 0.30,
      measuredAt: DateTime(2026),
    ),
  );

  @override
  Future<DecibelCheckResult> runCribCheck({
    required double currentAppVolume,
    Duration duration = const Duration(seconds: 3),
  }) async {
    return nextResult;
  }
}

class FakeTipJar implements TipJarService {
  @override
  Future<Map<String, String>> fetchLocalizedPrices(List<TipTier> tiers) async =>
      {for (final t in tiers) t.productId: t.fallbackPrice};

  @override
  Future<TipPurchaseResult> purchaseTip(TipTier tier) async =>
      const TipPurchaseResult(
        status: TipPurchaseStatus.succeeded,
        message: 'Thank you!',
      );
}

class FakeBluetoothAudio implements BluetoothAudioService {
  final StreamController<AudioRouteState> _stream =
      StreamController<AudioRouteState>.broadcast();

  AudioRouteState currentState = AudioRouteState.initial;
  bool selectSucceeds = true;
  bool pickerOpened = false;
  bool settingsOpened = false;
  bool permissionGranted = true;
  String? lastSelectedDeviceId;

  void emitRoute(AudioRouteState next) {
    currentState = next;
    _stream.add(next);
  }

  @override
  Stream<AudioRouteState> get routeStateStream => _stream.stream;

  @override
  Future<AudioRouteState> getRouteState() async => currentState;

  @override
  Future<bool> requestBluetoothPermission() async {
    if (permissionGranted) {
      currentState = AudioRouteState(
        activeDevice: currentState.activeDevice,
        availableDevices: currentState.availableDevices,
        bluetoothEnabled: currentState.bluetoothEnabled,
        permissionRequired: false,
      );
    }
    return permissionGranted;
  }

  @override
  Future<bool> selectDevice(String deviceId) async {
    lastSelectedDeviceId = deviceId;
    if (!selectSucceeds) return false;
    final updated = currentState.availableDevices
        .map((d) => d.copyWith(isActiveRoute: d.id == deviceId))
        .toList();
    final active = updated.firstWhere(
      (d) => d.id == deviceId,
      orElse: () => currentState.activeDevice,
    );
    currentState = AudioRouteState(
      activeDevice: active,
      availableDevices: updated,
      bluetoothEnabled: currentState.bluetoothEnabled,
      permissionRequired: currentState.permissionRequired,
    );
    return true;
  }

  @override
  Future<bool> openOutputPicker() async {
    pickerOpened = true;
    return true;
  }

  @override
  Future<bool> openBluetoothSettings() async {
    settingsOpened = true;
    return true;
  }

  @override
  void dispose() {
    _stream.close();
  }
}

void main() {
  late FakeAudioEngine audio;
  late FakeDeviceControl device;
  late FakeDecibelMeter decibel;
  late FakeBluetoothAudio bluetooth;
  late MemorySettingsStorage storage;
  late HushGlowController controller;

  setUp(() async {
    audio = FakeAudioEngine();
    device = FakeDeviceControl();
    decibel = FakeDecibelMeter();
    bluetooth = FakeBluetoothAudio();
    storage = MemorySettingsStorage();
    controller = HushGlowController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
      bluetoothAudio: bluetooth,
    );
    await controller.initialize();
  });

  tearDown(() {
    controller.dispose();
    bluetooth.dispose();
  });

  test('initializes to Deep Red 20% with zero-glare wake lock enabled', () {
    expect(controller.lightPreset, LightPreset.deepRed);
    expect(controller.brightness, closeTo(0.20, 0.001));
    expect(device.wakeLock, isTrue);
  });

  test('Night Modes configure expected light, sound, and Feed timer', () async {
    await controller.activateNightMode(NightModeType.feed);
    expect(controller.activeMode, NightModeType.feed);
    expect(controller.lightPreset, LightPreset.warmAmber);
    expect(controller.feedTimerVisible, isTrue);
    expect(controller.isPlaying, isTrue);
    expect(controller.selectedSound, const SoundSelection.builtIn(BuiltInSound.pinkNoise));

    await controller.activateNightMode(NightModeType.diaper);
    expect(controller.lightPreset, LightPreset.deepRed);
    expect(controller.brightness, closeTo(0.45, 0.001));
    expect(controller.feedTimerVisible, isFalse);
    expect(controller.selectedSound, const SoundSelection.builtIn(BuiltInSound.softShush));
  });

  test('long-pressing a Night Mode persists custom defaults across reload', () async {
    await controller.setLightPreset(LightPreset.softCandle);
    await controller.adjustBrightnessByDelta(0.30);
    await controller.selectSound(const SoundSelection.builtIn(BuiltInSound.whiteNoise));
    await controller.saveCurrentAsNightModeDefault(NightModeType.diaper);

    final reloaded = HushGlowController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
      bluetoothAudio: bluetooth,
    );
    await reloaded.initialize();
    await reloaded.activateNightMode(NightModeType.diaper);

    expect(reloaded.lightPreset, LightPreset.softCandle);
    expect(reloaded.selectedSound, const SoundSelection.builtIn(BuiltInSound.whiteNoise));
    reloaded.dispose();
  });

  test('Crib Decibel Check applies Safe Volume Cap and clamps future swipes', () async {
    await controller.setVolumeDirect(0.80);
    await controller.startAudio();

    final result = await controller.runCribDecibelCheck();
    expect(result.isSuccess, isTrue);
    expect(result.reading!.zone, DecibelSafetyZone.tooLoud);

    await controller.applyRecommendedSafeCap();
    expect(controller.safeVolumeCapEnabled, isTrue);
    expect(controller.volume, closeTo(0.30, 0.001));

    await controller.adjustVolumeByDelta(0.50);
    expect(controller.volume, closeTo(0.30, 0.001));
  });

  test('Touch Lock blocks brightness/volume gestures until unlocked', () async {
    final beforeBrightness = controller.brightness;
    await controller.lockScreen();

    await controller.adjustBrightnessByDelta(0.50);
    await controller.togglePlayPause();
    expect(controller.brightness, beforeBrightness);
    expect(controller.isPlaying, isFalse);

    await controller.unlockScreen();
    await controller.adjustBrightnessByDelta(0.20);
    expect(controller.brightness, greaterThan(beforeBrightness));
  });

  test('Record Your Shush saves local loop, supports brown blend, and falls back on delete', () async {
    final started = await controller.startShushRecording('custom_shush_0');
    expect(started, isTrue);
    expect(controller.isRecordingShush, isTrue);

    final saved = await controller.stopShushRecording();
    expect(saved, isTrue);
    final slot = controller.findShushSlot('custom_shush_0')!;
    expect(slot.hasRecording, isTrue);
    expect(slot.filePath, '/local/custom_shush_0.wav');

    await controller.selectSound(const SoundSelection.customShush('custom_shush_0'));
    expect(audio.lastCustomPath, '/local/custom_shush_0.wav');

    await controller.toggleShushBrownBlend('custom_shush_0', true);
    expect(audio.lastBlendBrown, isTrue);

    await controller.deleteShushRecording('custom_shush_0');
    expect(controller.findShushSlot('custom_shush_0')!.hasRecording, isFalse);
    expect(controller.selectedSound, const SoundSelection.builtIn(BuiltInSound.brownNoise));
  });

  test('Bluetooth routing selects connected speaker, handles live stream updates, and opens settings for paired-only devices', () async {
    const nurserySpeaker = BluetoothAudioDevice(
      id: 'bt_101',
      name: 'Nursery Speaker',
      kind: AudioOutputKind.bluetooth,
      isConnected: true,
      isActiveRoute: false,
      isPaired: true,
    );
    const pairedOnlyHeadphones = BluetoothAudioDevice(
      id: 'bt_AA:BB',
      name: 'Travel Buds',
      kind: AudioOutputKind.bluetooth,
      isConnected: false,
      isActiveRoute: false,
      isPaired: true,
    );

    bluetooth.currentState = const AudioRouteState(
      activeDevice: BluetoothAudioDevice.phoneSpeaker,
      availableDevices: [
        nurserySpeaker,
        pairedOnlyHeadphones,
        BluetoothAudioDevice.phoneSpeaker,
      ],
    );
    await controller.refreshAudioRoute();
    expect(controller.isBluetoothConnected, isFalse);
    expect(controller.audioRoute.bluetoothDevices.length, 2);

    // Selecting a connected Bluetooth speaker routes audio to it
    final routed = await controller.selectAudioDevice(nurserySpeaker);
    expect(routed, isTrue);
    expect(bluetooth.lastSelectedDeviceId, 'bt_101');
    expect(controller.isBluetoothConnected, isTrue);
    expect(controller.activeAudioDevice.name, 'Nursery Speaker');
    expect(controller.hudKind, GestureHudKind.audioOutput);

    // Selecting a paired-only device opens Bluetooth Settings
    final pairedResult = await controller.selectAudioDevice(pairedOnlyHeadphones);
    expect(pairedResult, isFalse);
    expect(bluetooth.settingsOpened, isTrue);
    expect(controller.bluetoothStatusMessage, contains('Travel Buds'));

    // Live route disconnect stream updates state back to Phone Speaker
    bluetooth.emitRoute(AudioRouteState.initial);
    await Future<void>.delayed(Duration.zero);
    expect(controller.isBluetoothConnected, isFalse);
    expect(controller.activeAudioDevice.name, 'Phone Speaker');
  });

  test('Bluetooth selection falls back to native output picker when direct switch is unsupported (iOS)', () async {
    const airPods = BluetoothAudioDevice(
      id: 'ios_bt_1',
      name: 'Nursery HomePod',
      kind: AudioOutputKind.bluetooth,
      isConnected: true,
      isActiveRoute: false,
      isPaired: true,
    );
    bluetooth.selectSucceeds = false;

    final opened = await controller.selectAudioDevice(airPods);
    expect(opened, isTrue);
    expect(bluetooth.pickerOpened, isTrue);
  });

  test('AudioRouteState.fromMap parses native platform channel payloads cleanly', () {
    final parsed = AudioRouteState.fromMap({
      'activeDevice': {
        'id': '42',
        'name': 'Hatch Speaker',
        'kind': 'bluetooth',
        'isConnected': true,
        'isActiveRoute': true,
        'isPaired': true,
      },
      'availableDevices': [
        {
          'id': '42',
          'name': 'Hatch Speaker',
          'kind': 'bluetooth',
          'isConnected': true,
          'isActiveRoute': true,
          'isPaired': true,
        },
        {
          'id': 'phone_speaker',
          'name': 'Phone Speaker',
          'kind': 'phone_speaker',
          'isConnected': true,
          'isActiveRoute': false,
          'isPaired': false,
        },
      ],
      'bluetoothEnabled': true,
      'permissionRequired': false,
      'canOpenNativeRoutePicker': true,
    });

    expect(parsed.isBluetoothConnected, isTrue);
    expect(parsed.activeDevice.name, 'Hatch Speaker');
    expect(parsed.availableDevices.length, 2);
  });
}
