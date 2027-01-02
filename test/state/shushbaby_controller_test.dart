import 'package:flutter_test/flutter_test.dart';
import 'package:shushbaby/models/decibel_reading.dart';
import 'package:shushbaby/models/light_preset.dart';
import 'package:shushbaby/models/night_mode.dart';
import 'package:shushbaby/models/sound_profile.dart';
import 'package:shushbaby/models/tip_tier.dart';
import 'package:shushbaby/services/audio_engine_service.dart';
import 'package:shushbaby/services/decibel_meter_service.dart';
import 'package:shushbaby/services/device_control_service.dart';
import 'package:shushbaby/services/settings_storage_service.dart';
import 'package:shushbaby/services/tip_jar_service.dart';
import 'package:shushbaby/state/shushbaby_controller.dart';

class FakeAudioEngine implements AudioEngineService {
  SoundSelection? lastSound;
  double lastVolume = 0;
  bool playing = false;
  bool lastBlendBrown = false;
  String? lastCustomPath;
  String? lastMixPrimaryId;
  String? lastMixSecondaryId;
  double lastMixBalance = 0.5;
  String? lastSoundLabel;
  bool recordAllowed = true;

  @override
  Future<void> startSound({
    required SoundSelection sound,
    required double volume,
    int fadeMs = 1800,
    String? customFilePath,
    bool blendBrownNoise = false,
    String? mixPrimarySoundId,
    String? mixSecondarySoundId,
    double mixBalance = 0.5,
    String? soundLabel,
  }) async {
    playing = true;
    lastSound = sound;
    lastVolume = volume;
    lastCustomPath = customFilePath;
    lastBlendBrown = blendBrownNoise;
    lastMixPrimaryId = mixPrimarySoundId;
    lastMixSecondaryId = mixSecondarySoundId;
    lastMixBalance = mixBalance;
    lastSoundLabel = soundLabel;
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
    String? mixPrimarySoundId,
    String? mixSecondarySoundId,
    double mixBalance = 0.5,
    String? soundLabel,
  }) async {
    lastSound = sound;
    lastVolume = volume;
    lastCustomPath = customFilePath;
    lastBlendBrown = blendBrownNoise;
    lastMixPrimaryId = mixPrimarySoundId;
    lastMixSecondaryId = mixSecondarySoundId;
    lastMixBalance = mixBalance;
    lastSoundLabel = soundLabel;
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

  @override
  Future<RecordedShushResult?> importAudioFile({
    required String sourcePath,
    required String slotId,
  }) async {
    return RecordedShushResult(filePath: '/local/$slotId.wav', durationSeconds: 30.0);
  }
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

void main() {
  late FakeAudioEngine audio;
  late FakeDeviceControl device;
  late FakeDecibelMeter decibel;
  late MemorySettingsStorage storage;
  late ShushBabyController controller;

  setUp(() async {
    audio = FakeAudioEngine();
    device = FakeDeviceControl();
    decibel = FakeDecibelMeter();
    storage = MemorySettingsStorage();
    controller = ShushBabyController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
    );
    await controller.initialize();
  });

  tearDown(() => controller.dispose());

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

    final reloaded = ShushBabyController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
    );
    await reloaded.initialize();
    await reloaded.activateNightMode(NightModeType.diaper);

    expect(reloaded.lightPreset, LightPreset.softCandle);
    expect(reloaded.selectedSound, const SoundSelection.builtIn(BuiltInSound.whiteNoise));
    reloaded.dispose();
  });

  test('saving a mode stores toggles, persists them, and can be undone', () async {
    await controller.saveCurrentAsNightModeDefault(
      NightModeType.feed,
      autoDim: true,
      fadeToBlack: true,
      hapticsEnabled: false,
    );
    final saved = controller.nightModes[NightModeType.feed]!;
    expect(saved.autoDim, isTrue);
    expect(saved.fadeToBlack, isTrue);
    expect(saved.hapticsEnabled, isFalse);

    final reloaded = ShushBabyController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
    );
    await reloaded.initialize();
    expect(reloaded.nightModes[NightModeType.feed]!.hapticsEnabled, isFalse);
    reloaded.dispose();

    await controller.undoNightModeSave(NightModeType.feed);
    final restored = controller.nightModes[NightModeType.feed]!;
    expect(restored.autoDim, isFalse);
    expect(restored.hapticsEnabled, isTrue);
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

  test('Custom Sound Mixes save, play, persist across reload, and delete cleanly', () async {
    final mix = await controller.saveCustomMix(
      label: 'Cozy Storm',
      primarySound: BuiltInSound.brownNoise,
      secondarySound: BuiltInSound.rainThunder,
      balance: 0.4,
    );

    expect(controller.customMixes.length, 1);
    expect(controller.selectedSound, SoundSelection.customMix(mix.id));
    expect(controller.activeSoundLabel, 'Cozy Storm');
    expect(audio.lastMixPrimaryId, 'brown_noise');
    expect(audio.lastMixSecondaryId, 'rain_thunder');
    expect(audio.lastMixBalance, closeTo(0.4, 0.001));
    expect(audio.lastSoundLabel, 'Cozy Storm');

    // Reload controller from persisted storage
    final reloaded = ShushBabyController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
    );
    await reloaded.initialize();
    expect(reloaded.customMixes.length, 1);
    expect(reloaded.customMixes.first.label, 'Cozy Storm');
    expect(reloaded.selectedSound, SoundSelection.customMix(mix.id));

    await reloaded.deleteCustomMix(mix.id);
    expect(reloaded.customMixes, isEmpty);
    expect(reloaded.selectedSound, const SoundSelection.builtIn(BuiltInSound.brownNoise));
    reloaded.dispose();
  });

  test('Imported sounds & extra recording slots support rename, brown blend, and persistence', () async {
    final imported = await controller.importCustomSound(
      sourcePath: '/tmp/lullaby.mp3',
      displayName: 'Lullaby',
      selectAndPlay: true,
    );
    expect(imported, isTrue);
    expect(controller.importedSounds.length, 1);
    final importedId = controller.importedSounds.first.slotId;

    await controller.renameCustomSound(importedId, 'Music Box');
    expect(controller.activeSoundLabel, 'Music Box');

    await controller.toggleShushBrownBlend(importedId, true);
    expect(controller.findShushSlot(importedId)!.blendWithBrownNoise, isTrue);
    expect(audio.lastBlendBrown, isTrue);

    final extraSlot = await controller.addShushSlot(label: 'Grandma Shush');
    expect(controller.shushSlots.length, 4);
    await controller.startShushRecording(extraSlot.slotId);
    await controller.stopShushRecording();

    final reloaded = ShushBabyController(
      audioEngine: audio,
      deviceControl: device,
      decibelMeter: decibel,
      storage: storage,
      tipJar: FakeTipJar(),
    );
    await reloaded.initialize();
    expect(reloaded.importedSounds.length, 1);
    expect(reloaded.importedSounds.first.label, 'Music Box');
    expect(reloaded.importedSounds.first.blendWithBrownNoise, isTrue);
    expect(reloaded.shushSlots.length, 4);
    expect(reloaded.findShushSlot(extraSlot.slotId)?.hasRecording, isTrue);

    await reloaded.deleteShushRecording(extraSlot.slotId);
    expect(reloaded.shushSlots.length, 3);
    reloaded.dispose();
  });
}
