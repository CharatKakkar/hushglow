import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/bluetooth_audio_device.dart';
import '../models/decibel_reading.dart';
import '../models/light_preset.dart';
import '../models/night_mode.dart';
import '../models/shush_recording.dart';
import '../models/sleep_timer.dart';
import '../models/sound_profile.dart';
import '../models/tip_tier.dart';
import '../services/audio_engine_service.dart';
import '../services/bluetooth_audio_service.dart';
import '../services/decibel_meter_service.dart';
import '../services/device_control_service.dart';
import '../services/settings_storage_service.dart';
import '../services/tip_jar_service.dart';

enum GestureHudKind { brightness, volume, soundStatus, modeSaved, audioOutput }

/// Central state controller for HushGlow.
/// Coordinates nightlight brightness/color, real-time synthesized sound,
/// context Night Modes, Sleep & Feed timers, Touch Lock, Safe Volume Cap,
/// Crib Decibel Check, Custom Shush slots, Bluetooth audio output routing,
/// and local-only persistence.
class HushGlowController extends ChangeNotifier {
  HushGlowController({
    required this._audioEngine,
    required this._deviceControl,
    required this._decibelMeter,
    required this._storage,
    required this._tipJar,
    BluetoothAudioService? bluetoothAudio,
    this._overlayAutoHideDuration = const Duration(seconds: 5),
  })  : _bluetoothAudio = bluetoothAudio ?? NativeBluetoothAudioService(),
        _ownsBluetoothAudio = bluetoothAudio == null,
        _nightModes = NightModeConfig.defaults(),
        _shushSlots = ShushRecordingSlot.defaultSlots();

  final AudioEngineService _audioEngine;
  final DeviceControlService _deviceControl;
  final DecibelMeterService _decibelMeter;
  final SettingsStorageService _storage;
  final TipJarService _tipJar;
  final BluetoothAudioService _bluetoothAudio;
  final bool _ownsBluetoothAudio;
  final Duration _overlayAutoHideDuration;

  // Light state (PRD FR-1 default: Deep Red at 20% brightness)
  LightPreset _lightPreset = LightPreset.deepRed;
  double _brightness = 0.20;
  bool _keepScreenAwake = true;
  bool _restoreBrightnessOnExit = true;

  // Audio state
  SoundSelection _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
  double _volume = 0.40;
  bool _isPlaying = false;
  SleepTimerPreset _sleepTimer = SleepTimerPreset.allNight;
  Duration? _sleepTimeRemaining;

  // Safe Volume Cap (PRD FR-4)
  bool _safeVolumeCapEnabled = false;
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

  // Custom Shush slots (PRD FR-7)
  List<ShushRecordingSlot> _shushSlots;
  String? _recordingSlotId;
  int _recordingElapsedSeconds = 0;

  // UI & Lock state (PRD FR-1, FR-6)
  bool _controlsVisible = false;
  bool _isLocked = false;
  GestureHudKind? _hudKind;
  String _hudLabel = '';
  double? _hudProgress;
  int _lastVolumeHapticBucket = 4;

  // Bluetooth & audio output route state
  AudioRouteState _audioRoute = AudioRouteState.initial;
  bool _isRefreshingBluetooth = false;
  String? _bluetoothStatusMessage;
  StreamSubscription<AudioRouteState>? _routeSubscription;

  // Tip Jar prices (cached locally when online; offline defaults always work)
  Map<String, String> _tipPrices = {
    for (final t in TipTier.defaults) t.productId: t.fallbackPrice,
  };

  // Timers
  Timer? _overlayTimer;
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

  List<ShushRecordingSlot> get shushSlots => List.unmodifiable(_shushSlots);
  String? get recordingSlotId => _recordingSlotId;
  bool get isRecordingShush => _recordingSlotId != null;
  int get recordingElapsedSeconds => _recordingElapsedSeconds;

  bool get controlsVisible => _controlsVisible;
  bool get isLocked => _isLocked;
  GestureHudKind? get hudKind => _hudKind;
  String get hudLabel => _hudLabel;
  double? get hudProgress => _hudProgress;
  Map<String, String> get tipPrices => Map.unmodifiable(_tipPrices);

  AudioRouteState get audioRoute => _audioRoute;
  BluetoothAudioDevice get activeAudioDevice => _audioRoute.activeDevice;
  bool get isBluetoothConnected => _audioRoute.isBluetoothConnected;
  bool get isRefreshingBluetooth => _isRefreshingBluetooth;
  String? get bluetoothStatusMessage => _bluetoothStatusMessage;

  String get activeSoundLabel {
    if (_selectedSound.isCustomShush) {
      final slot = findShushSlot(_selectedSound.customSlotId!);
      return slot?.label ?? 'My Shush';
    }
    return _selectedSound.builtIn!.label;
  }

  ShushRecordingSlot? findShushSlot(String slotId) {
    for (final slot in _shushSlots) {
      if (slot.slotId == slotId) return slot;
    }
    return null;
  }

  Future<void> initialize() async {
    final data = await _storage.load();
    if (data.isNotEmpty) {
      _lightPreset = LightPreset.fromId(data['lightPreset'] as String?);
      _brightness = ((data['brightness'] as num?)?.toDouble() ?? 0.20).clamp(0.0, 1.0);
      _selectedSound = SoundSelection.fromId(data['selectedSound'] as String?);
      _volume = ((data['volume'] as num?)?.toDouble() ?? 0.40).clamp(0.0, 1.0);
      _sleepTimer = SleepTimerPreset.fromId(data['sleepTimer'] as String?);
      _safeVolumeCapEnabled = (data['safeVolumeCapEnabled'] as bool?) ?? false;
      _safeVolumeCap = ((data['safeVolumeCap'] as num?)?.toDouble() ?? 0.65).clamp(0.10, 1.0);
      _keepScreenAwake = (data['keepScreenAwake'] as bool?) ?? true;
      _restoreBrightnessOnExit = (data['restoreBrightnessOnExit'] as bool?) ?? true;

      final savedModes = data['nightModes'];
      if (savedModes is Map<String, dynamic>) {
        for (final mode in NightModeType.values) {
          final modeJson = savedModes[mode.id];
          if (modeJson is Map<String, dynamic>) {
            _nightModes[mode] = NightModeConfig.fromJson(modeJson, _nightModes[mode]!);
          }
        }
      }

      final savedSlots = data['shushSlots'];
      if (savedSlots is List) {
        final defaults = ShushRecordingSlot.defaultSlots();
        _shushSlots = List.generate(defaults.length, (i) {
          if (i < savedSlots.length && savedSlots[i] is Map<String, dynamic>) {
            return ShushRecordingSlot.fromJson(
              savedSlots[i] as Map<String, dynamic>,
              defaults[i],
            );
          }
          return defaults[i];
        });
      }
    }

    if (_safeVolumeCapEnabled && _volume > _safeVolumeCap) {
      _volume = _safeVolumeCap;
    }

    _routeSubscription?.cancel();
    _routeSubscription = _bluetoothAudio.routeStateStream.listen(_handleRouteStateUpdate);
    await refreshAudioRoute(silent: true);

    await _syncHardwareBrightness();
    await _deviceControl.setWakeLock(_keepScreenAwake && _lightPreset != LightPreset.blackout);
    notifyListeners();
  }

  // MARK: - Full-Screen Gesture Handlers (FR-1)

  void handleSingleTap() {
    if (_isLocked) return;
    _controlsVisible = !_controlsVisible;
    if (_controlsVisible) {
      _resetOverlayAutoHide();
    } else {
      _overlayTimer?.cancel();
    }
    notifyListeners();
  }

  void keepOverlayAlive() {
    if (_controlsVisible) {
      _resetOverlayAutoHide();
    }
  }

  void hideOverlay() {
    _overlayTimer?.cancel();
    if (_controlsVisible) {
      _controlsVisible = false;
      notifyListeners();
    }
  }

  Future<void> adjustBrightnessByDelta(double delta) async {
    if (_isLocked) return;
    _cancelModeLightTimers();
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
    _persistDebounced();
    notifyListeners();
  }

  Future<void> setLightPreset(LightPreset preset) async {
    if (_isLocked) return;
    _cancelModeLightTimers();
    _lightPreset = preset;
    if (preset != LightPreset.blackout && _brightness < 0.05) {
      _brightness = 0.20;
    }
    await _syncHardwareBrightness();
    await _deviceControl.setWakeLock(_keepScreenAwake && preset != LightPreset.blackout);
    await _deviceControl.hapticTick();
    keepOverlayAlive();
    _persistDebounced();
    notifyListeners();
  }

  Future<void> adjustVolumeByDelta(double delta) async {
    if (_isLocked) return;
    final next = (_volume + delta).clamp(0.0, effectiveMaxVolume);
    final bucket = (next * 10).round();
    if (bucket != _lastVolumeHapticBucket) {
      _lastVolumeHapticBucket = bucket;
      await _deviceControl.hapticTick();
    }
    _volume = next;
    if (_isPlaying) {
      await _audioEngine.setVolume(volume: _volume, fadeMs: 80);
    }
    final capSuffix =
        _safeVolumeCapEnabled && _volume >= _safeVolumeCap - 0.005 ? ' (Safe Cap)' : '';
    _showHud(
      GestureHudKind.volume,
      'Volume ${(_volume * 100).round()}%$capSuffix',
      _volume,
    );
    _persistDebounced();
    notifyListeners();
  }

  Future<void> setVolumeDirect(double value) async {
    _volume = value.clamp(0.0, effectiveMaxVolume);
    if (_isPlaying) {
      await _audioEngine.setVolume(volume: _volume, fadeMs: 120);
    }
    _persistDebounced();
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_isLocked) return;
    await _deviceControl.hapticConfirm();
    if (_isPlaying) {
      await stopAudio();
    } else {
      await startAudio();
    }
  }

  Future<void> startAudio({int fadeMs = 1800}) async {
    String? customPath;
    var blendBrown = false;
    if (_selectedSound.isCustomShush) {
      final slot = findShushSlot(_selectedSound.customSlotId!);
      if (slot == null || !slot.hasRecording || slot.filePath == null) {
        _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      } else {
        customPath = slot.filePath;
        blendBrown = slot.blendWithBrownNoise;
      }
    }

    _isPlaying = true;
    await _audioEngine.startSound(
      sound: _selectedSound,
      volume: _volume,
      fadeMs: fadeMs,
      customFilePath: customPath,
      blendBrownNoise: blendBrown,
    );
    _scheduleSleepTimer();
    _showHud(GestureHudKind.soundStatus, 'Playing $activeSoundLabel', null);
    notifyListeners();
  }

  Future<void> stopAudio({int fadeMs = 1800}) async {
    _isPlaying = false;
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
    }
    _selectedSound = sound;
    await _deviceControl.hapticTick();

    if (_isPlaying) {
      final slot = sound.isCustomShush ? findShushSlot(sound.customSlotId!) : null;
      await _audioEngine.switchSound(
        sound: sound,
        volume: _volume,
        crossfadeMs: 1500,
        customFilePath: slot?.filePath,
        blendBrownNoise: slot?.blendWithBrownNoise ?? false,
      );
    } else {
      await startAudio();
    }
    _persistDebounced();
    notifyListeners();
  }

  Future<void> setSleepTimer(SleepTimerPreset preset) async {
    _sleepTimer = preset;
    await _deviceControl.hapticTick();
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
    if (config.autoDimAfterSeconds != null && config.autoDimTargetBrightness != null) {
      _diaperAutoDimTimer = Timer(
        Duration(seconds: config.autoDimAfterSeconds!),
        () async {
          _brightness = config.autoDimTargetBrightness!;
          await _syncHardwareBrightness();
          notifyListeners();
        },
      );
    }

    // Sleep mode: fade display smoothly to blackout over 30 seconds
    if (config.fadeToBlackSeconds != null) {
      _startFadeToBlackout(config.fadeToBlackSeconds!);
    }

    await _syncHardwareBrightness();
    await _deviceControl.setWakeLock(_keepScreenAwake && _lightPreset != LightPreset.blackout);
    await _deviceControl.hapticConfirm();
    await startAudio(fadeMs: 1500);
    keepOverlayAlive();
    _persistDebounced();
    notifyListeners();
  }

  /// Long-pressing a Night Mode pill saves current light, sound, volume, and timer as its default.
  Future<void> saveCurrentAsNightModeDefault(NightModeType mode) async {
    final existing = _nightModes[mode]!;
    _nightModes[mode] = existing.copyWith(
      lightPreset: _lightPreset,
      brightness: _brightness,
      sound: _selectedSound,
      volume: _volume,
      sleepTimer: _sleepTimer,
    );
    await _deviceControl.hapticConfirm();
    _showHud(GestureHudKind.modeSaved, 'Saved ${mode.label} defaults', null);
    _persistDebounced();
    notifyListeners();
  }

  void resetFeedTimer() {
    _feedElapsed = Duration.zero;
    _deviceControl.hapticTick();
    notifyListeners();
  }

  // MARK: - Accidental-Touch Lock (FR-6)

  Future<void> lockScreen() async {
    _isLocked = true;
    _controlsVisible = false;
    _overlayTimer?.cancel();
    await _deviceControl.hapticConfirm();
    notifyListeners();
  }

  Future<void> unlockScreen() async {
    if (!_isLocked) return;
    _isLocked = false;
    await _deviceControl.hapticConfirm();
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
    await _deviceControl.hapticConfirm();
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
    final started = await _audioEngine.startShushRecording(slotId: slotId);
    if (!started) return false;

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

    await _deviceControl.hapticConfirm();
    _persistDebounced();
    notifyListeners();
    return true;
  }

  Future<void> toggleShushBrownBlend(String slotId, bool blend) async {
    _shushSlots = _shushSlots.map((slot) {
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
      );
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

    _shushSlots = _shushSlots.map((s) {
      if (s.slotId != slotId) return s;
      return s.copyWith(
        hasRecording: false,
        durationSeconds: 0.0,
        clearFilePath: true,
      );
    }).toList();

    if (_selectedSound.customSlotId == slotId) {
      _selectedSound = const SoundSelection.builtIn(BuiltInSound.brownNoise);
      if (_isPlaying) {
        await startAudio(fadeMs: 600);
      }
    }
    _persistDebounced();
    notifyListeners();
  }

  // MARK: - Bluetooth & Audio Output Routing

  Future<void> refreshAudioRoute({bool silent = false}) async {
    if (!silent) {
      _isRefreshingBluetooth = true;
      _bluetoothStatusMessage = null;
      notifyListeners();
    }

    final next = await _bluetoothAudio.getRouteState();
    _audioRoute = next;
    _isRefreshingBluetooth = false;
    notifyListeners();
  }

  Future<bool> requestBluetoothPermission() async {
    final granted = await _bluetoothAudio.requestBluetoothPermission();
    await refreshAudioRoute(silent: true);
    if (!granted) {
      _bluetoothStatusMessage =
          'Bluetooth permission is needed to list paired speakers. You can still connect via Bluetooth Settings.';
      notifyListeners();
    } else {
      _bluetoothStatusMessage = null;
      await _deviceControl.hapticConfirm();
      notifyListeners();
    }
    return granted;
  }

  Future<bool> selectAudioDevice(BluetoothAudioDevice device) async {
    _bluetoothStatusMessage = null;
    if (!device.isConnected && device.isBluetooth) {
      // Paired but not currently connected — open system picker / Bluetooth settings to connect.
      final opened = await _bluetoothAudio.openBluetoothSettings();
      _bluetoothStatusMessage = opened
          ? 'Connect to ${device.name} in Bluetooth Settings, then return to HushGlow.'
          : 'Turn on ${device.name} and connect it in your device Bluetooth Settings.';
      notifyListeners();
      return false;
    }

    final switched = await _bluetoothAudio.selectDevice(device.id);
    if (switched) {
      await _deviceControl.hapticConfirm();
      await refreshAudioRoute(silent: true);
      _showHud(GestureHudKind.audioOutput, 'Audio: ${device.name}', null);
      notifyListeners();
      return true;
    }

    // Some platforms (notably iOS) require the native route picker to switch outputs.
    final pickerOpened = await _bluetoothAudio.openOutputPicker();
    if (!pickerOpened) {
      _bluetoothStatusMessage =
          'Use Choose Audio Output or Bluetooth Settings to switch to ${device.name}.';
      notifyListeners();
    }
    return pickerOpened;
  }

  Future<bool> openAudioOutputPicker() async {
    await _deviceControl.hapticTick();
    _bluetoothStatusMessage = null;
    final opened = await _bluetoothAudio.openOutputPicker();
    if (!opened) {
      final settingsOpened = await _bluetoothAudio.openBluetoothSettings();
      if (!settingsOpened) {
        _bluetoothStatusMessage =
            'Open your device Bluetooth settings to connect a speaker or headphones.';
        notifyListeners();
      }
      return settingsOpened;
    }
    return true;
  }

  Future<bool> openBluetoothSettings() async {
    await _deviceControl.hapticTick();
    _bluetoothStatusMessage = null;
    final opened = await _bluetoothAudio.openBluetoothSettings();
    if (!opened) {
      _bluetoothStatusMessage =
          'Unable to open Bluetooth settings on this device.';
      notifyListeners();
    }
    return opened;
  }

  void _handleRouteStateUpdate(AudioRouteState next) {
    final previousId = _audioRoute.activeDevice.id;
    _audioRoute = next;
    if (next.activeDevice.id != previousId) {
      _showHud(
        GestureHudKind.audioOutput,
        'Audio: ${next.activeDevice.name}',
        null,
      );
    }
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
    if (_restoreBrightnessOnExit) {
      await _deviceControl.restoreSystemBrightness();
    }
  }

  Future<void> handleAppLifecycleResume() async {
    await _syncHardwareBrightness();
    await refreshAudioRoute(silent: true);
  }

  Future<void> loadTipPrices() async {
    _tipPrices = await _tipJar.fetchLocalizedPrices(TipTier.defaults);
    notifyListeners();
  }

  Future<TipPurchaseResult> purchaseTip(TipTier tier) {
    return _tipJar.purchaseTip(tier);
  }

  // MARK: - Internal helpers

  void _resetOverlayAutoHide() {
    _overlayTimer?.cancel();
    _overlayTimer = Timer(_overlayAutoHideDuration, () {
      _controlsVisible = false;
      notifyListeners();
    });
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
    final duration = _sleepTimer.duration;
    if (duration == null) {
      _sleepTimeRemaining = null;
      return;
    }

    _sleepTimeRemaining = duration;
    final baseVolume = _volume;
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
        final factor = next.inSeconds / fadeSec;
        await _audioEngine.setVolume(volume: baseVolume * factor, fadeMs: 900);
      }
      notifyListeners();
    });
  }

  void _cancelModeLightTimers() {
    _diaperAutoDimTimer?.cancel();
    _sleepBlackoutTimer?.cancel();
    _isFadingToBlackout = false;
  }

  Future<void> _syncHardwareBrightness() async {
    // Keep hardware backlight gently scaled while using software alpha dimming at the very bottom.
    final hwBrightness = _lightPreset == LightPreset.blackout
        ? 0.01
        : (_brightness < 0.25 ? 0.01 + _brightness * 0.4 : _brightness);
    await _deviceControl.setScreenBrightness(hwBrightness);
  }

  void _persistDebounced() {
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
        'nightModes': {
          for (final entry in _nightModes.entries) entry.key.id: entry.value.toJson(),
        },
        'shushSlots': _shushSlots.map((s) => s.toJson()).toList(),
      }),
    );
  }

  @override
  void dispose() {
    _routeSubscription?.cancel();
    if (_ownsBluetoothAudio) {
      _bluetoothAudio.dispose();
    }
    _overlayTimer?.cancel();
    _hudTimer?.cancel();
    _feedTickTimer?.cancel();
    _sleepTickTimer?.cancel();
    _diaperAutoDimTimer?.cancel();
    _sleepBlackoutTimer?.cancel();
    _recordingTickTimer?.cancel();
    super.dispose();
  }
}
