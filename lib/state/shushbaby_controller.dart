import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/custom_sound_mix.dart';
import '../models/decibel_reading.dart';
import '../models/light_preset.dart';
import '../models/night_mode.dart';
import '../models/shush_recording.dart';
import '../models/sleep_timer.dart';
import '../models/sound_profile.dart';
import '../models/tip_tier.dart';
import '../services/audio_engine_service.dart';
import '../services/decibel_meter_service.dart';
import '../services/device_control_service.dart';
import '../services/settings_storage_service.dart';
import '../services/tip_jar_service.dart';

enum GestureHudKind { brightness, volume, soundStatus, modeSaved }

/// Central state controller for ShushBaby.
/// Coordinates nightlight brightness/color, real-time synthesized sound,
/// context Night Modes, Sleep & Feed timers, Touch Lock, Safe Volume Cap,
/// Crib Decibel Check, Custom Shush slots, and local-only persistence.
class ShushBabyController extends ChangeNotifier {
  ShushBabyController({
    required this._audioEngine,
    required this._deviceControl,
    required this._decibelMeter,
    required this._storage,
    required this._tipJar,
  })  : _nightModes = NightModeConfig.defaults(),
        _shushSlots = ShushRecordingSlot.defaultSlots();

  final AudioEngineService _audioEngine;
  final DeviceControlService _deviceControl;
  final DecibelMeterService _decibelMeter;
  final SettingsStorageService _storage;
  final TipJarService _tipJar;

  // Light state (PRD FR-1 default: Deep Red at 20% brightness)
  LightPreset _lightPreset = LightPreset.deepRed;
  double _brightness = 0.20;
  bool _keepScreenAwake = true;
  bool _hapticsEnabled = true;
  bool _restoreBrightnessOnExit = true;

  // Audio state
  SoundSelection _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
  double _volume = 0.40;
  bool _isPlaying = false;
  double _sleepFadeFactor = 1.0;
  SleepTimerPreset _sleepTimer = SleepTimerPreset.allNight;
  Duration? _sleepTimeRemaining;

  // Safe Volume Cap (PRD FR-4)
  bool _safeVolumeCapEnabled = true;
  double _safeVolumeCap = 0.65;
  DecibelReading? _lastDecibelReading;
  bool _isCheckingDecibels = false;
  String? _decibelError;

  // Night Modes (PRD FR-2)
  NightModeType? _activeMode;
  final Map<NightModeType, NightModeConfig> _nightModes;
  bool _feedTimerVisible = false;
  Duration _feedElapsed = Duration.zero;
  bool _isFadingToBlackout = false;
  // True once a mode's automatic dim/fade changed light; not a user edit.
  bool _lightAutoAdjusted = false;

  // Custom Shush slots (PRD FR-7)
  List<ShushRecordingSlot> _shushSlots;
  // Sounds the parent imported from audio files (unlimited, on-device only).
  List<ShushRecordingSlot> _importedSounds = [];
  // User-created custom blends of two built-in synthesized sounds.
  List<CustomSoundMix> _customMixes = [];
  String? _recordingSlotId;
  int _recordingElapsedSeconds = 0;
  String? _recordingError;

  // UI & Lock state (PRD FR-1, FR-6)
  bool _isLocked = false;
  GestureHudKind? _hudKind;
  String _hudLabel = '';
  double? _hudProgress;
  int _lastVolumeHapticBucket = 4;

  // Tip Jar prices (cached locally when online; offline defaults always work)
  Map<String, String> _tipPrices = {
    for (final t in TipTier.defaults) t.productId: t.fallbackPrice,
  };

  // Timers
  Timer? _hudTimer;
  Timer? _feedTickTimer;
  Timer? _sleepTickTimer;
  Timer? _diaperAutoDimTimer;
  Timer? _sleepBlackoutTimer;
  Timer? _recordingTickTimer;

  // Public getters
  LightPreset get lightPreset => _lightPreset;
  double get brightness => _brightness;
  bool get keepScreenAwake => _keepScreenAwake;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get restoreBrightnessOnExit => _restoreBrightnessOnExit;
  SoundSelection get selectedSound => _selectedSound;
  double get volume => _volume;
  double get effectiveMaxVolume => _safeVolumeCapEnabled ? _safeVolumeCap : 1.0;
  bool get isPlaying => _isPlaying;
  SleepTimerPreset get sleepTimer => _sleepTimer;
  Duration? get sleepTimeRemaining => _sleepTimeRemaining;

  bool get safeVolumeCapEnabled => _safeVolumeCapEnabled;
  double get safeVolumeCap => _safeVolumeCap;
  DecibelReading? get lastDecibelReading => _lastDecibelReading;
  bool get isCheckingDecibels => _isCheckingDecibels;
  String? get decibelError => _decibelError;

  NightModeType? get activeMode => _activeMode;
  Map<NightModeType, NightModeConfig> get nightModes => Map.unmodifiable(_nightModes);
  bool get feedTimerVisible => _feedTimerVisible;
  Duration get feedElapsed => _feedElapsed;
  bool get isFadingToBlackout => _isFadingToBlackout;

  /// True when the active mode's saved defaults differ from current settings.
  bool get activeModeHasUnsavedChanges {
    final mode = _activeMode;
    if (mode == null) return false;
    final saved = _nightModes[mode]!;
    bool differs(double a, double b) => (a - b).abs() > 0.005;
    if (differs(_volume, saved.volume.clamp(0.0, effectiveMaxVolume))) return true;
    if (_selectedSound.id != saved.sound.id) return true;
    if (_sleepTimer != saved.sleepTimer) return true;
    if (_lightAutoAdjusted || _isFadingToBlackout) return false;
    return differs(_brightness, saved.brightness) ||
        _lightPreset != saved.lightPreset;
  }

  List<ShushRecordingSlot> get shushSlots => List.unmodifiable(_shushSlots);
  List<ShushRecordingSlot> get importedSounds => List.unmodifiable(_importedSounds);
  List<CustomSoundMix> get customMixes => List.unmodifiable(_customMixes);
  String? get recordingSlotId => _recordingSlotId;
  bool get isRecordingShush => _recordingSlotId != null;
  int get recordingElapsedSeconds => _recordingElapsedSeconds;
  String? get recordingError => _recordingError;

  /// Controls stay visible whenever the screen is unlocked; Lock hides them.
  bool get controlsVisible => !_isLocked;
  bool get isLocked => _isLocked;
  GestureHudKind? get hudKind => _hudKind;
  String get hudLabel => _hudLabel;
  double? get hudProgress => _hudProgress;
  Map<String, String> get tipPrices => Map.unmodifiable(_tipPrices);

  String get activeSoundLabel {
    if (_selectedSound.isCustomShush) {
      final slot = findShushSlot(_selectedSound.customSlotId!);
      return slot?.label ?? 'My Shush';
    }
    if (_selectedSound.isCustomMix) {
      final mix = findCustomMix(_selectedSound.customMixId!);
      return mix?.label ?? 'Custom Mix';
    }
    return _selectedSound.builtIn!.label;
  }

  ShushRecordingSlot? findShushSlot(String slotId) {
    for (final slot in [..._shushSlots, ..._importedSounds]) {
      if (slot.slotId == slotId) return slot;
    }
    return null;
  }

  CustomSoundMix? findCustomMix(String mixId) {
    for (final mix in _customMixes) {
      if (mix.id == mixId) return mix;
    }
    return null;
  }

  bool isDefaultShushSlot(String slotId) =>
      slotId == 'custom_shush_0' ||
      slotId == 'custom_shush_1' ||
      slotId == 'custom_shush_2';

  Future<void> initialize() async {
    final data = await _storage.load();
    if (data.isNotEmpty) {
      _lightPreset = LightPreset.fromId(data['lightPreset'] as String?);
      _brightness = ((data['brightness'] as num?)?.toDouble() ?? 0.20).clamp(0.0, 1.0);
      _selectedSound = SoundSelection.fromId(data['selectedSound'] as String?);
      _volume = ((data['volume'] as num?)?.toDouble() ?? 0.40).clamp(0.0, 1.0);
      _sleepTimer = SleepTimerPreset.fromId(data['sleepTimer'] as String?);
      _safeVolumeCapEnabled = (data['safeVolumeCapEnabled'] as bool?) ?? true;
      _safeVolumeCap = ((data['safeVolumeCap'] as num?)?.toDouble() ?? 0.65).clamp(0.10, 1.0);
      _keepScreenAwake = (data['keepScreenAwake'] as bool?) ?? true;
      _restoreBrightnessOnExit = (data['restoreBrightnessOnExit'] as bool?) ?? true;
      _hapticsEnabled = (data['hapticsEnabled'] as bool?) ?? true;

      final savedModes = data['nightModes'];
      if (savedModes is Map<String, dynamic>) {
        for (final mode in NightModeType.values) {
          final modeJson = savedModes[mode.id];
          if (modeJson is Map<String, dynamic>) {
            _nightModes[mode] = NightModeConfig.fromJson(modeJson, _nightModes[mode]!);
          }
        }
      }

      final savedImports = data['importedSounds'];
      if (savedImports is List) {
        _importedSounds = [
          for (final item in savedImports)
            if (item is Map<String, dynamic>)
              ShushRecordingSlot.fromJson(
                item,
                const ShushRecordingSlot(
                  slotId: 'custom_shush_import_0',
                  label: 'Imported sound',
                  hasRecording: false,
                ),
              ),
        ].where((s) => s.hasRecording && s.filePath != null).toList();
      }

      final savedMixes = data['customMixes'];
      if (savedMixes is List) {
        _customMixes = [
          for (final item in savedMixes)
            if (item is Map<String, dynamic>) ?CustomSoundMix.tryFromJson(item),
        ];
      }

      final savedSlots = data['shushSlots'];
      if (savedSlots is List) {
        final defaults = ShushRecordingSlot.defaultSlots();
        final loadedDefaults = List.generate(defaults.length, (i) {
          if (i < savedSlots.length && savedSlots[i] is Map<String, dynamic>) {
            return ShushRecordingSlot.fromJson(
              savedSlots[i] as Map<String, dynamic>,
              defaults[i],
            );
          }
          return defaults[i];
        });
        final extras = <ShushRecordingSlot>[];
        for (var i = defaults.length; i < savedSlots.length; i++) {
          final item = savedSlots[i];
          if (item is Map<String, dynamic>) {
            final slot = ShushRecordingSlot.fromJson(
              item,
              ShushRecordingSlot(
                slotId: 'custom_shush_rec_$i',
                label: 'Custom Recording',
                hasRecording: false,
              ),
            );
            extras.add(slot);
          }
        }
        _shushSlots = [...loadedDefaults, ...extras];
      }
    }

    await _relocateShushFiles();

    if (_safeVolumeCapEnabled && _volume > _safeVolumeCap) {
      _volume = _safeVolumeCap;
    }

    await _syncHardwareBrightness();
    await _deviceControl.setWakeLock(_keepScreenAwake && _lightPreset != LightPreset.blackout);
    notifyListeners();
  }

  // MARK: - Full-Screen Gesture Handlers (FR-1)

  /// Controls are always visible while unlocked, so a tap no longer toggles them.
  void handleSingleTap() {}

  void hideOverlay() {}

  Future<void> adjustBrightnessByDelta(double delta) async {
    if (_isLocked) return;
    _cancelModeLightTimers();
    _activeMode = null;
    if (_lightPreset == LightPreset.blackout && delta > 0) {
      _lightPreset = LightPreset.deepRed;
      _brightness = 0.05;
    }
    _brightness = (_brightness + delta).clamp(0.0, 1.0);
    await _syncHardwareBrightness();
    _showHud(
      GestureHudKind.brightness,
      'Light ${(_brightness * 100).round()}%',
      _brightness,
    );
    _persistSoon();
    notifyListeners();
  }

  Future<void> setLightPreset(LightPreset preset) async {
    if (_isLocked) return;
    _cancelModeLightTimers();
    _activeMode = null;
    _lightPreset = preset;
    if (preset != LightPreset.blackout && _brightness < 0.05) {
      _brightness = 0.20;
    }
    await _syncHardwareBrightness();
    await _deviceControl.setWakeLock(_keepScreenAwake && preset != LightPreset.blackout);
    await _haptic(confirm: false);
    _persistDebounced();
    notifyListeners();
  }

  Future<void> adjustVolumeByDelta(double delta) async {
    if (_isLocked) return;
    final next = (_volume + delta).clamp(0.0, effectiveMaxVolume);
    final bucket = (next * 10).round();
    if (bucket != _lastVolumeHapticBucket) {
      _lastVolumeHapticBucket = bucket;
      await _haptic(confirm: false);
    }
    _volume = next;
    if (_isPlaying) {
      await _audioEngine.setVolume(volume: _volume * _sleepFadeFactor, fadeMs: 80);
    }
    final capSuffix =
        _safeVolumeCapEnabled && _volume >= _safeVolumeCap - 0.005 ? ' (Safe Cap)' : '';
    _showHud(
      GestureHudKind.volume,
      'Volume ${(_volume * 100).round()}%$capSuffix',
      _volume,
    );
    _persistSoon();
    notifyListeners();
  }

  Future<void> setVolumeDirect(double value) async {
    _volume = value.clamp(0.0, effectiveMaxVolume);
    if (_isPlaying) {
      await _audioEngine.setVolume(volume: _volume * _sleepFadeFactor, fadeMs: 120);
    }
    _persistDebounced();
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_isLocked) return;
    await _haptic(confirm: true);
    if (_isPlaying) {
      await stopAudio();
    } else {
      await startAudio();
    }
  }

  Future<void> startAudio({int fadeMs = 1800}) async {
    String? customPath;
    var blendBrown = false;
    String? mixPrimaryId;
    String? mixSecondaryId;
    var mixBalance = 0.5;

    if (_selectedSound.isCustomShush) {
      final slot = findShushSlot(_selectedSound.customSlotId!);
      if (slot == null || !slot.hasRecording || slot.filePath == null) {
        _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      } else {
        customPath = slot.filePath;
        blendBrown = slot.blendWithBrownNoise;
      }
    } else if (_selectedSound.isCustomMix) {
      final mix = findCustomMix(_selectedSound.customMixId!);
      if (mix == null) {
        _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      } else {
        mixPrimaryId = mix.primarySound.id;
        mixSecondaryId = mix.secondarySound.id;
        mixBalance = mix.balance;
      }
    }

    _isPlaying = true;
    await _audioEngine.startSound(
      sound: _selectedSound,
      volume: _volume,
      fadeMs: fadeMs,
      customFilePath: customPath,
      blendBrownNoise: blendBrown,
      mixPrimarySoundId: mixPrimaryId,
      mixSecondarySoundId: mixSecondaryId,
      mixBalance: mixBalance,
      soundLabel: activeSoundLabel,
    );
    _scheduleSleepTimer();
    _showHud(GestureHudKind.soundStatus, 'Playing $activeSoundLabel', null);
    notifyListeners();
  }

  Future<void> stopAudio({int fadeMs = 1800}) async {
    _isPlaying = false;
    _sleepFadeFactor = 1.0;
    _sleepTickTimer?.cancel();
    _sleepTimeRemaining = null;
    await _audioEngine.stopSound(fadeMs: fadeMs);
    _showHud(GestureHudKind.soundStatus, 'Fading Out', null);
    notifyListeners();
  }

  Future<void> selectSound(SoundSelection sound) async {
    if (_isLocked) return;
    if (sound.isCustomShush) {
      final slot = findShushSlot(sound.customSlotId!);
      if (slot == null || !slot.hasRecording) return;
    } else if (sound.isCustomMix) {
      final mix = findCustomMix(sound.customMixId!);
      if (mix == null) return;
    }
    _selectedSound = sound;
    unawaited(_haptic(confirm: false));

    if (_isPlaying) {
      final slot = sound.isCustomShush ? findShushSlot(sound.customSlotId!) : null;
      final mix = sound.isCustomMix ? findCustomMix(sound.customMixId!) : null;
      await _audioEngine.switchSound(
        sound: sound,
        volume: _volume,
        crossfadeMs: 1500,
        customFilePath: slot?.filePath,
        blendBrownNoise: slot?.blendWithBrownNoise ?? false,
        mixPrimarySoundId: mix?.primarySound.id,
        mixSecondarySoundId: mix?.secondarySound.id,
        mixBalance: mix?.balance ?? 0.5,
        soundLabel: activeSoundLabel,
      );
    } else {
      await startAudio();
    }
    _persistDebounced();
    notifyListeners();
  }

  Future<void> setSleepTimer(SleepTimerPreset preset) async {
    _sleepTimer = preset;
    await _haptic(confirm: false);
    if (_isPlaying) {
      _scheduleSleepTimer();
    }
    _persistDebounced();
    notifyListeners();
  }

  // MARK: - Context Night Modes (FR-2)

  Future<void> activateNightMode(NightModeType mode) async {
    if (_isLocked) return;
    final config = _nightModes[mode]!;
    _cancelModeLightTimers();

    _activeMode = mode;
    _lightPreset = config.lightPreset;
    _brightness = config.brightness;
    _volume = config.volume.clamp(0.0, effectiveMaxVolume);
    _selectedSound = config.sound;
    _sleepTimer = config.sleepTimer;
    _hapticsEnabled = config.hapticsEnabled;

    // Feed elapsed timer behavior
    if (config.showFeedTimer) {
      _feedTimerVisible = true;
      _feedElapsed = Duration.zero;
      _startFeedTimer();
    } else {
      _feedTimerVisible = false;
      _feedTickTimer?.cancel();
    }

    // Diaper mode: auto-dim smoothly after 5 minutes
    if (config.autoDim) {
      _diaperAutoDimTimer = Timer(
        Duration(seconds: config.autoDimAfterSeconds ?? NightModeConfig.defaultAutoDimSeconds),
        () async {
          _brightness = config.autoDimTargetBrightness ?? NightModeConfig.defaultAutoDimBrightness;
          _lightAutoAdjusted = true;
          await _syncHardwareBrightness();
          notifyListeners();
        },
      );
    }

    // Sleep mode: fade display smoothly to blackout over 30 seconds
    if (config.fadeToBlack) {
      _startFadeToBlackout(config.fadeToBlackSeconds ?? NightModeConfig.defaultFadeToBlackSeconds);
    }

    await _syncHardwareBrightness();
    await _deviceControl.setWakeLock(_keepScreenAwake && _lightPreset != LightPreset.blackout);
    await _haptic(confirm: true);
    if (_isPlaying) {
      String? path;
      var blend = false;
      String? mixPrimaryId;
      String? mixSecondaryId;
      var mixBalance = 0.5;
      if (_selectedSound.isCustomShush) {
        final slot = findShushSlot(_selectedSound.customSlotId!);
        if (slot == null || !slot.hasRecording || slot.filePath == null) {
          _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
        } else {
          path = slot.filePath;
          blend = slot.blendWithBrownNoise;
        }
      } else if (_selectedSound.isCustomMix) {
        final mix = findCustomMix(_selectedSound.customMixId!);
        if (mix == null) {
          _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
        } else {
          mixPrimaryId = mix.primarySound.id;
          mixSecondaryId = mix.secondarySound.id;
          mixBalance = mix.balance;
        }
      }
      await _audioEngine.switchSound(
        sound: _selectedSound,
        volume: _volume,
        crossfadeMs: 1500,
        customFilePath: path,
        blendBrownNoise: blend,
        mixPrimarySoundId: mixPrimaryId,
        mixSecondarySoundId: mixSecondaryId,
        mixBalance: mixBalance,
        soundLabel: activeSoundLabel,
      );
      _scheduleSleepTimer();
    } else {
      await startAudio(fadeMs: 1500);
    }
    _persistDebounced();
    notifyListeners();
  }

  final Map<NightModeType, NightModeConfig> _previousModeConfigs = {};

  /// Saves current light, sound, volume and timer (plus optional toggles) as
  /// the mode's default. The previous config is kept so it can be undone.
  Future<void> saveCurrentAsNightModeDefault(
    NightModeType mode, {
    bool? autoDim,
    bool? fadeToBlack,
    bool? hapticsEnabled,
  }) async {
    final existing = _nightModes[mode]!;
    _previousModeConfigs[mode] = existing;
    _nightModes[mode] = existing.copyWith(
      lightPreset: _lightPreset,
      brightness: _brightness,
      sound: _selectedSound,
      volume: _volume,
      sleepTimer: _sleepTimer,
      autoDim: autoDim,
      fadeToBlack: fadeToBlack,
      hapticsEnabled: hapticsEnabled,
    );
    await _haptic(confirm: true);
    _showHud(GestureHudKind.modeSaved, 'Saved ${mode.label} defaults', null);
    _persistDebounced();
    notifyListeners();
  }

  bool canUndoModeSave(NightModeType mode) => _previousModeConfigs.containsKey(mode);

  Future<void> undoNightModeSave(NightModeType mode) async {
    final previous = _previousModeConfigs.remove(mode);
    if (previous == null) return;
    _nightModes[mode] = previous;
    _persistDebounced();
    notifyListeners();
  }

  void resetFeedTimer() {
    _feedElapsed = Duration.zero;
    _haptic(confirm: false);
    notifyListeners();
  }

  // MARK: - Accidental-Touch Lock (FR-6)

  Future<void> lockScreen() async {
    _isLocked = true;
    await _haptic(confirm: true);
    notifyListeners();
  }

  Future<void> unlockScreen() async {
    if (!_isLocked) return;
    _isLocked = false;
    await _haptic(confirm: true);
    notifyListeners();
  }

  // MARK: - Crib Decibel Check & Safe Cap (FR-4)

  Future<DecibelCheckResult> runCribDecibelCheck({
    Duration duration = const Duration(seconds: 3),
  }) async {
    _isCheckingDecibels = true;
    _decibelError = null;
    notifyListeners();

    final result = await _decibelMeter.runCribCheck(
      currentAppVolume: _volume,
      duration: duration,
    );

    _isCheckingDecibels = false;
    if (result.isSuccess) {
      _lastDecibelReading = result.reading;
    } else {
      _decibelError = result.errorMessage;
    }
    notifyListeners();
    return result;
  }

  Future<void> applyRecommendedSafeCap() async {
    final reading = _lastDecibelReading;
    if (reading == null) return;
    _safeVolumeCap = reading.recommendedMaxVolume.clamp(0.10, 1.0);
    _safeVolumeCapEnabled = true;
    if (_volume > _safeVolumeCap) {
      _volume = _safeVolumeCap;
      if (_isPlaying) {
        await _audioEngine.setVolume(volume: _volume, fadeMs: 400);
      }
    }
    await _haptic(confirm: true);
    _persistDebounced();
    notifyListeners();
  }

  Future<void> setSafeVolumeCapEnabled(bool enabled) async {
    _safeVolumeCapEnabled = enabled;
    if (enabled && _volume > _safeVolumeCap) {
      _volume = _safeVolumeCap;
      if (_isPlaying) {
        await _audioEngine.setVolume(volume: _volume, fadeMs: 300);
      }
    }
    _persistDebounced();
    notifyListeners();
  }

  // MARK: - Custom "Record Your Shush" (FR-7)

  Future<bool> startShushRecording(String slotId) async {
    if (_isPlaying) {
      await stopAudio(fadeMs: 250);
    }
    _recordingError = null;
    final started = await _audioEngine.startShushRecording(slotId: slotId);
    if (!started) {
      _recordingError = 'Could not start recording. Check microphone permission.';
      notifyListeners();
      return false;
    }

    _recordingSlotId = slotId;
    _recordingElapsedSeconds = 0;
    _recordingTickTimer?.cancel();
    _recordingTickTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _recordingElapsedSeconds += 1;
      notifyListeners();
      if (_recordingElapsedSeconds >= 10) {
        stopShushRecording();
      }
    });
    notifyListeners();
    return true;
  }

  Future<bool> stopShushRecording() async {
    final slotId = _recordingSlotId;
    if (slotId == null) return false;

    _recordingTickTimer?.cancel();
    _recordingSlotId = null;

    final result = await _audioEngine.stopShushRecording(slotId: slotId);
    _recordingElapsedSeconds = 0;
    if (result == null) {
      _recordingError = 'Recording too short. Please record at least 3 seconds.';
      notifyListeners();
      return false;
    }

    _shushSlots = _shushSlots.map((slot) {
      if (slot.slotId != slotId) return slot;
      return slot.copyWith(
        hasRecording: true,
        filePath: result.filePath,
        durationSeconds: result.durationSeconds,
      );
    }).toList();

    await _haptic(confirm: true);
    _persistDebounced();
    notifyListeners();
    return true;
  }

  Future<void> toggleShushBrownBlend(String slotId, bool blend) async {
    _shushSlots = _shushSlots.map((slot) {
      if (slot.slotId != slotId) return slot;
      return slot.copyWith(blendWithBrownNoise: blend);
    }).toList();
    _importedSounds = _importedSounds.map((slot) {
      if (slot.slotId != slotId) return slot;
      return slot.copyWith(blendWithBrownNoise: blend);
    }).toList();

    if (_isPlaying && _selectedSound.customSlotId == slotId) {
      final slot = findShushSlot(slotId);
      await _audioEngine.switchSound(
        sound: _selectedSound,
        volume: _volume,
        crossfadeMs: 600,
        customFilePath: slot?.filePath,
        blendBrownNoise: blend,
        soundLabel: activeSoundLabel,
      );
    }
    _persistDebounced();
    notifyListeners();
  }

  /// Adds a new custom recording slot beyond the 3 default Shush slots.
  Future<ShushRecordingSlot> addShushSlot({required String label}) async {
    final trimmed = label.trim();
    final slot = ShushRecordingSlot(
      slotId: 'custom_shush_rec_${DateTime.now().microsecondsSinceEpoch}',
      label: trimmed.isEmpty ? 'My Recording' : trimmed,
      hasRecording: false,
    );
    _shushSlots = [..._shushSlots, slot];
    _persistDebounced();
    notifyListeners();
    return slot;
  }

  /// Renames any custom sound (recorded slot, imported audio file, or custom mix).
  Future<void> renameCustomSound(String id, String newLabel) async {
    final trimmed = newLabel.trim();
    if (trimmed.isEmpty) return;

    _shushSlots = _shushSlots.map((s) {
      if (s.slotId != id) return s;
      return s.copyWith(label: trimmed);
    }).toList();
    _importedSounds = _importedSounds.map((s) {
      if (s.slotId != id) return s;
      return s.copyWith(label: trimmed);
    }).toList();
    _customMixes = _customMixes.map((m) {
      if (m.id != id) return m;
      return m.copyWith(label: trimmed);
    }).toList();

    _persistDebounced();
    notifyListeners();
  }

  /// Creates or updates a saved custom 2-sound mix.
  Future<CustomSoundMix> saveCustomMix({
    String? existingId,
    required String label,
    required BuiltInSound primarySound,
    required BuiltInSound secondarySound,
    required double balance,
    bool selectAndPlay = true,
  }) async {
    final trimmed = label.trim();
    final effectiveLabel = trimmed.isEmpty
        ? '${primarySound.label} + ${secondarySound.label}'
        : trimmed;
    final mixId = existingId ?? 'custom_mix_${DateTime.now().microsecondsSinceEpoch}';
    final mix = CustomSoundMix(
      id: mixId,
      label: effectiveLabel,
      primarySound: primarySound,
      secondarySound: secondarySound,
      balance: balance.clamp(0.0, 1.0),
    );

    final exists = _customMixes.any((m) => m.id == mixId);
    if (exists) {
      _customMixes = _customMixes.map((m) => m.id == mixId ? mix : m).toList();
    } else {
      _customMixes = [..._customMixes, mix];
    }

    _persistDebounced();
    notifyListeners();
    unawaited(_haptic(confirm: true));

    if (selectAndPlay) {
      await selectSound(SoundSelection.customMix(mix.id));
    }
    return mix;
  }

  /// Streams a temporary live preview of a 2-sound mix while editing.
  Future<void> previewCustomMix({
    required BuiltInSound primarySound,
    required BuiltInSound secondarySound,
    required double balance,
    String label = 'Preview Mix',
  }) async {
    _isPlaying = true;
    await _audioEngine.startSound(
      sound: const SoundSelection.customMix('custom_mix_preview'),
      volume: _volume,
      fadeMs: 400,
      mixPrimarySoundId: primarySound.id,
      mixSecondarySoundId: secondarySound.id,
      mixBalance: balance.clamp(0.0, 1.0),
      soundLabel: label,
    );
    notifyListeners();
  }

  Future<void> deleteCustomMix(String mixId) async {
    _customMixes = _customMixes.where((m) => m.id != mixId).toList();
    if (_selectedSound.customMixId == mixId) {
      _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      if (_isPlaying) {
        await startAudio(fadeMs: 600);
      }
    }
    _persistDebounced();
    notifyListeners();
  }

  /// Imports a user-picked audio file as a new custom looping sound.
  Future<bool> importCustomSound({
    required String sourcePath,
    required String displayName,
    bool selectAndPlay = false,
  }) async {
    final slotId = 'custom_shush_import_${DateTime.now().microsecondsSinceEpoch}';
    final result = await _audioEngine.importAudioFile(
      sourcePath: sourcePath,
      slotId: slotId,
    );
    if (result == null) return false;
    final trimmed = displayName.trim();
    _importedSounds = [
      ..._importedSounds,
      ShushRecordingSlot(
        slotId: slotId,
        label: trimmed.isEmpty ? 'My Sound' : trimmed,
        hasRecording: true,
        durationSeconds: result.durationSeconds,
        filePath: result.filePath,
      ),
    ];
    await _deviceControl.hapticConfirm();
    _persistDebounced();
    notifyListeners();
    if (selectAndPlay) {
      await selectSound(SoundSelection.customShush(slotId));
    }
    return true;
  }

  Future<void> deleteImportedSound(String slotId) async {
    final slot = findShushSlot(slotId);
    if (slot == null) return;
    await _audioEngine.deleteShushRecording(slotId: slotId, filePath: slot.filePath);
    _importedSounds = _importedSounds.where((s) => s.slotId != slotId).toList();
    if (_selectedSound.customSlotId == slotId) {
      _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      if (_isPlaying) {
        await startAudio(fadeMs: 600);
      }
    }
    _persistDebounced();
    notifyListeners();
  }

  Future<void> deleteShushRecording(String slotId) async {
    final slot = findShushSlot(slotId);
    if (slot == null) return;

    await _audioEngine.deleteShushRecording(
      slotId: slotId,
      filePath: slot.filePath,
    );

    if (isDefaultShushSlot(slotId)) {
      _shushSlots = _shushSlots.map((s) {
        if (s.slotId != slotId) return s;
        return s.copyWith(
          hasRecording: false,
          durationSeconds: 0.0,
          clearFilePath: true,
        );
      }).toList();
    } else {
      _shushSlots = _shushSlots.where((s) => s.slotId != slotId).toList();
    }

    if (_selectedSound.customSlotId == slotId) {
      _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      if (_isPlaying) {
        await startAudio(fadeMs: 600);
      }
    }
    _persistDebounced();
    notifyListeners();
  }

  // MARK: - Settings & Tip Jar

  Future<void> setKeepScreenAwake(bool enabled) async {
    _keepScreenAwake = enabled;
    await _deviceControl.setWakeLock(enabled && _lightPreset != LightPreset.blackout);
    _persistDebounced();
    notifyListeners();
  }

  Future<void> setRestoreBrightnessOnExit(bool enabled) async {
    _restoreBrightnessOnExit = enabled;
    _persistDebounced();
    notifyListeners();
  }

  Future<void> handleAppLifecycleBackground() async {
    if (_persistTimer?.isActive ?? false) _persistDebounced();
    if (_restoreBrightnessOnExit) {
      await _deviceControl.restoreSystemBrightness();
    }
  }

  Future<void> handleAppLifecycleResume() async {
    await _syncHardwareBrightness();
  }

  Future<void> loadTipPrices() async {
    _tipPrices = await _tipJar.fetchLocalizedPrices(TipTier.defaults);
    notifyListeners();
  }

  Future<TipPurchaseResult> purchaseTip(TipTier tier) {
    return _tipJar.purchaseTip(tier);
  }

  // MARK: - Internal helpers

  /// Saved absolute paths can go stale (e.g. iOS container path changes after an
  /// update). Re-resolve by file name under the current app data directory.
  Future<void> _relocateShushFiles() async {
    try {
      final base = await _deviceControl.getAppDataDirectory();
      if (base == null || base.isEmpty) return;
      ShushRecordingSlot relocate(ShushRecordingSlot slot) {
        final path = slot.filePath;
        if (!slot.hasRecording || path == null || File(path).existsSync()) {
          return slot;
        }
        final name = path.split(RegExp(r'[\\/]')).last;
        final sub = '$base${Platform.pathSeparator}shush_loops${Platform.pathSeparator}$name';
        if (File(sub).existsSync()) return slot.copyWith(filePath: sub);
        final root = '$base${Platform.pathSeparator}$name';
        return File(root).existsSync() ? slot.copyWith(filePath: root) : slot;
      }

      _shushSlots = _shushSlots.map(relocate).toList();
      _importedSounds = _importedSounds.map(relocate).toList();
    } catch (_) {}
  }

  Future<void> _haptic({required bool confirm}) async {
    if (!_hapticsEnabled) return;
    if (confirm) {
      await _deviceControl.hapticConfirm();
    } else {
      await _deviceControl.hapticTick();
    }
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsEnabled = enabled;
    _persistDebounced();
    notifyListeners();
  }

  void _showHud(GestureHudKind kind, String label, double? progress) {
    _hudKind = kind;
    _hudLabel = label;
    _hudProgress = progress;
    _hudTimer?.cancel();
    _hudTimer = Timer(const Duration(milliseconds: 1400), () {
      _hudKind = null;
      notifyListeners();
    });
  }

  void _startFeedTimer() {
    _feedTickTimer?.cancel();
    _feedTickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _feedElapsed += const Duration(seconds: 1);
      notifyListeners();
    });
  }

  void _startFadeToBlackout(int seconds) {
    _sleepBlackoutTimer?.cancel();
    _isFadingToBlackout = true;
    _lightAutoAdjusted = true;
    const ticks = 30;
    final startBrightness = _brightness;
    var step = 0;
    final intervalMs = (seconds * 1000 / ticks).round().clamp(50, 5000);
    _sleepBlackoutTimer = Timer.periodic(Duration(milliseconds: intervalMs), (timer) async {
      step++;
      final progress = (step / ticks).clamp(0.0, 1.0);
      _brightness = startBrightness * (1.0 - progress);
      if (progress >= 1.0) {
        timer.cancel();
        _isFadingToBlackout = false;
        _lightPreset = LightPreset.blackout;
        _brightness = 0.0;
        await _deviceControl.setWakeLock(false);
      }
      await _syncHardwareBrightness();
      notifyListeners();
    });
  }

  void _scheduleSleepTimer() {
    _sleepTickTimer?.cancel();
    _sleepFadeFactor = 1.0;
    final duration = _sleepTimer.duration;
    if (duration == null) {
      _sleepTimeRemaining = null;
      return;
    }

    _sleepTimeRemaining = duration;
    const fadeSec = 300; // 5-minute smooth fade-out per PRD FR-3

    _sleepTickTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final remaining = _sleepTimeRemaining;
      if (remaining == null || !_isPlaying) {
        timer.cancel();
        return;
      }
      final next = remaining - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        timer.cancel();
        _sleepTimeRemaining = null;
        await stopAudio(fadeMs: 800);
        return;
      }
      _sleepTimeRemaining = next;

      if (next.inSeconds <= fadeSec) {
        // Fade relative to the *current* user volume, so manual changes stick.
        final remainingFade = next.inSeconds.clamp(0, fadeSec);
        final elapsedFade = duration.inSeconds < fadeSec ? fadeSec - duration.inSeconds : 0;
        final factor = remainingFade / (fadeSec - elapsedFade);
        _sleepFadeFactor = factor.clamp(0.0, 1.0);
        await _audioEngine.setVolume(volume: _volume * _sleepFadeFactor, fadeMs: 900);
      }
      notifyListeners();
    });
  }

  void _cancelModeLightTimers() {
    _diaperAutoDimTimer?.cancel();
    _sleepBlackoutTimer?.cancel();
    _isFadingToBlackout = false;
    _lightAutoAdjusted = false;
  }

  Future<void> _syncHardwareBrightness() async {
    // Keep hardware backlight gently scaled while using software alpha dimming at the very bottom.
    final hwBrightness = _lightPreset == LightPreset.blackout
        ? 0.01
        : (_brightness < 0.25 ? 0.01 + _brightness * 0.96 : _brightness);
    await _deviceControl.setScreenBrightness(hwBrightness);
  }

  Timer? _persistTimer;

  /// Coalesces rapid gesture updates into a single write.
  void _persistSoon() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 500), _persistDebounced);
  }

  void _persistDebounced() {
    _persistTimer?.cancel();
    unawaited(
      _storage.save({
        'lightPreset': _lightPreset.id,
        'brightness': _brightness,
        'selectedSound': _selectedSound.id,
        'volume': _volume,
        'sleepTimer': _sleepTimer.id,
        'safeVolumeCapEnabled': _safeVolumeCapEnabled,
        'safeVolumeCap': _safeVolumeCap,
        'keepScreenAwake': _keepScreenAwake,
        'restoreBrightnessOnExit': _restoreBrightnessOnExit,
        'hapticsEnabled': _hapticsEnabled,
        'nightModes': {
          for (final entry in _nightModes.entries) entry.key.id: entry.value.toJson(),
        },
        'shushSlots': _shushSlots.map((s) => s.toJson()).toList(),
        'importedSounds': _importedSounds.map((s) => s.toJson()).toList(),
        'customMixes': _customMixes.map((m) => m.toJson()).toList(),
      }),
    );
  }

  bool _disposed = false;

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_persistTimer?.isActive ?? false) _persistDebounced();
    _hudTimer?.cancel();
    _feedTickTimer?.cancel();
    _sleepTickTimer?.cancel();
    _diaperAutoDimTimer?.cancel();
    _sleepBlackoutTimer?.cancel();
    _recordingTickTimer?.cancel();
    super.dispose();
  }
}
