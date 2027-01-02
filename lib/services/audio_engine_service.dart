import 'package:flutter/services.dart';

import '../models/sound_profile.dart';
import 'platform_channels.dart';

/// Result returned after recording and locally crossfade-looping a custom Shush clip.
class RecordedShushResult {
  const RecordedShushResult({
    required this.filePath,
    required this.durationSeconds,
  });

  final String filePath;
  final double durationSeconds;
}

/// Abstract real-time DSP audio & custom Shush recording engine.
abstract class AudioEngineService {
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
  });

  Future<void> stopSound({int fadeMs = 1800});

  Future<void> setVolume({required double volume, int fadeMs = 120});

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
  });

  Future<bool> startShushRecording({required String slotId});

  Future<RecordedShushResult?> stopShushRecording({required String slotId});

  Future<void> deleteShushRecording({
    required String slotId,
    String? filePath,
  });

  /// Decodes a user-picked audio file into an on-device seamless loop.
  Future<RecordedShushResult?> importAudioFile({
    required String sourcePath,
    required String slotId,
  });
}

/// Native iOS (`AVAudioEngine`) & Android (`ShushBabyAudioService` / `AudioTrack`)
/// audio engine bridge with graceful fallback when running in headless tests.
class NativeAudioEngineService implements AudioEngineService {
  NativeAudioEngineService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(ShushBabyChannels.audio);

  final MethodChannel _channel;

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
    try {
      await _channel.invokeMethod<void>('startSound', {
        'soundId': sound.id,
        'volume': volume.clamp(0.0, 1.0),
        'fadeMs': fadeMs,
        'customFilePath': customFilePath,
        'blendBrownNoise': blendBrownNoise,
        'mixPrimarySoundId': mixPrimarySoundId,
        'mixSecondarySoundId': mixSecondarySoundId,
        'mixBalance': mixBalance.clamp(0.0, 1.0),
        'soundLabel': soundLabel,
      });
    } on MissingPluginException {
      // Safe no-op in widget tests or unsupported platforms.
    }
  }

  @override
  Future<void> stopSound({int fadeMs = 1800}) async {
    try {
      await _channel.invokeMethod<void>('stopSound', {'fadeMs': fadeMs});
    } on MissingPluginException {
      // Safe no-op in widget tests.
    }
  }

  @override
  Future<void> setVolume({required double volume, int fadeMs = 120}) async {
    try {
      await _channel.invokeMethod<void>('setVolume', {
        'volume': volume.clamp(0.0, 1.0),
        'fadeMs': fadeMs,
      });
    } on MissingPluginException {
      // Safe no-op.
    }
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
    try {
      await _channel.invokeMethod<void>('switchSound', {
        'soundId': sound.id,
        'volume': volume.clamp(0.0, 1.0),
        'crossfadeMs': crossfadeMs,
        'customFilePath': customFilePath,
        'blendBrownNoise': blendBrownNoise,
        'mixPrimarySoundId': mixPrimarySoundId,
        'mixSecondarySoundId': mixSecondarySoundId,
        'mixBalance': mixBalance.clamp(0.0, 1.0),
        'soundLabel': soundLabel,
      });
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  @override
  Future<bool> startShushRecording({required String slotId}) async {
    try {
      final started = await _channel.invokeMethod<bool>(
        'startShushRecording',
        {'slotId': slotId},
      );
      return started ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<RecordedShushResult?> stopShushRecording({
    required String slotId,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'stopShushRecording',
        {'slotId': slotId},
      );
      if (raw == null || raw['filePath'] == null) return null;
      return RecordedShushResult(
        filePath: raw['filePath'] as String,
        durationSeconds: (raw['durationSeconds'] as num?)?.toDouble() ?? 3.0,
      );
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<RecordedShushResult?> importAudioFile({
    required String sourcePath,
    required String slotId,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'importAudioFile',
        {'sourcePath': sourcePath, 'slotId': slotId},
      );
      if (raw == null || raw['filePath'] == null) return null;
      return RecordedShushResult(
        filePath: raw['filePath'] as String,
        durationSeconds: (raw['durationSeconds'] as num?)?.toDouble() ?? 0.0,
      );
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> deleteShushRecording({
    required String slotId,
    String? filePath,
  }) async {
    try {
      await _channel.invokeMethod<void>('deleteShushRecording', {
        'slotId': slotId,
        'filePath': filePath,
      });
    } on MissingPluginException {
      // Safe no-op.
    }
  }
}
