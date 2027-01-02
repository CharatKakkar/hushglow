import 'light_preset.dart';
import 'sleep_timer.dart';
import 'sound_profile.dart';

/// Context-aware one-tap Night Modes designed for 3 a.m. baby care.
enum NightModeType {
  feed(id: 'feed', label: 'Feed'),
  diaper(id: 'diaper', label: 'Diaper'),
  sleep(id: 'sleep', label: 'Sleep');

  const NightModeType({required this.id, required this.label});

  final String id;
  final String label;

  static NightModeType? tryFromId(String? id) {
    for (final mode in NightModeType.values) {
      if (mode.id == id) return mode;
    }
    return null;
  }
}

/// Customizable preset configuration for a single Night Mode.
class NightModeConfig {
  const NightModeConfig({
    required this.type,
    required this.lightPreset,
    required this.brightness,
    required this.sound,
    required this.volume,
    required this.sleepTimer,
    this.showFeedTimer = false,
    this.autoDimAfterSeconds,
    this.autoDimTargetBrightness,
    this.fadeToBlackSeconds,
    this.autoDim = false,
    this.fadeToBlack = false,
    this.hapticsEnabled = true,
  });

  final NightModeType type;
  final LightPreset lightPreset;
  final double brightness;
  final SoundSelection sound;
  final double volume;
  final SleepTimerPreset sleepTimer;
  final bool showFeedTimer;
  final int? autoDimAfterSeconds;
  final double? autoDimTargetBrightness;
  final int? fadeToBlackSeconds;

  /// User-toggleable behaviours saved per mode.
  final bool autoDim;
  final bool fadeToBlack;
  final bool hapticsEnabled;

  static const int defaultAutoDimSeconds = 300;
  static const double defaultAutoDimBrightness = 0.10;
  static const int defaultFadeToBlackSeconds = 30;

  NightModeConfig copyWith({
    LightPreset? lightPreset,
    double? brightness,
    SoundSelection? sound,
    double? volume,
    SleepTimerPreset? sleepTimer,
    bool? autoDim,
    bool? fadeToBlack,
    bool? hapticsEnabled,
  }) {
    return NightModeConfig(
      type: type,
      lightPreset: lightPreset ?? this.lightPreset,
      brightness: (brightness ?? this.brightness).clamp(0.0, 1.0),
      sound: sound ?? this.sound,
      volume: (volume ?? this.volume).clamp(0.0, 1.0),
      sleepTimer: sleepTimer ?? this.sleepTimer,
      showFeedTimer: showFeedTimer,
      autoDimAfterSeconds: autoDimAfterSeconds,
      autoDimTargetBrightness: autoDimTargetBrightness,
      fadeToBlackSeconds: fadeToBlackSeconds,
      autoDim: autoDim ?? this.autoDim,
      fadeToBlack: fadeToBlack ?? this.fadeToBlack,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.id,
        'lightPreset': lightPreset.id,
        'brightness': brightness,
        'sound': sound.id,
        'volume': volume,
        'sleepTimer': sleepTimer.id,
        'autoDim': autoDim,
        'fadeToBlack': fadeToBlack,
        'hapticsEnabled': hapticsEnabled,
      };

  static NightModeConfig fromJson(
    Map<String, dynamic> json,
    NightModeConfig fallback,
  ) {
    return fallback.copyWith(
      lightPreset: LightPreset.fromId(json['lightPreset'] as String?),
      brightness: (json['brightness'] as num?)?.toDouble(),
      sound: SoundSelection.fromId(json['sound'] as String?),
      volume: (json['volume'] as num?)?.toDouble(),
      sleepTimer: SleepTimerPreset.fromId(json['sleepTimer'] as String?),
      autoDim: json['autoDim'] as bool?,
      fadeToBlack: json['fadeToBlack'] as bool?,
      hapticsEnabled: json['hapticsEnabled'] as bool?,
    );
  }

  static Map<NightModeType, NightModeConfig> defaults() => {
        NightModeType.feed: const NightModeConfig(
          type: NightModeType.feed,
          lightPreset: LightPreset.warmAmber,
          brightness: 0.15,
          sound: SoundSelection.builtIn(BuiltInSound.pinkNoise),
          volume: 0.35,
          sleepTimer: SleepTimerPreset.allNight,
          showFeedTimer: true,
        ),
        NightModeType.diaper: const NightModeConfig(
          type: NightModeType.diaper,
          lightPreset: LightPreset.deepRed,
          brightness: 0.45,
          sound: SoundSelection.builtIn(BuiltInSound.softShush),
          volume: 0.45,
          sleepTimer: SleepTimerPreset.allNight,
          autoDimAfterSeconds: 300,
          autoDimTargetBrightness: 0.10,
          autoDim: true,
        ),
        NightModeType.sleep: const NightModeConfig(
          type: NightModeType.sleep,
          lightPreset: LightPreset.deepRed,
          brightness: 0.12,
          sound: SoundSelection.builtIn(BuiltInSound.brownNoise),
          volume: 0.45,
          sleepTimer: SleepTimerPreset.allNight,
          fadeToBlackSeconds: 30,
          fadeToBlack: true,
        ),
      };
}
