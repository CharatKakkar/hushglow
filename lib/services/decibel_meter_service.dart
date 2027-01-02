import 'package:flutter/services.dart';

import '../dsp/decibel_estimator.dart';
import '../models/decibel_reading.dart';
import 'platform_channels.dart';

/// Result of a single on-demand 3-second Crib Decibel Check.
class DecibelCheckResult {
  const DecibelCheckResult({
    this.reading,
    this.permissionDenied = false,
    this.errorMessage,
  });

  final DecibelReading? reading;
  final bool permissionDenied;
  final String? errorMessage;

  bool get isSuccess => reading != null && !permissionDenied;
}

/// On-demand, strictly in-memory microphone dBA sampler (PRD FR-4).
abstract class DecibelMeterService {
  Future<DecibelCheckResult> runCribCheck({
    required double currentAppVolume,
    Duration duration = const Duration(seconds: 3),
  });
}

class NativeDecibelMeterService implements DecibelMeterService {
  NativeDecibelMeterService({
    MethodChannel? channel,
    DecibelEstimator? estimator,
  })  : _channel = channel ?? const MethodChannel(ShushBabyChannels.decibel),
        _estimator = estimator ?? const DecibelEstimator();

  final MethodChannel _channel;
  final DecibelEstimator _estimator;

  @override
  Future<DecibelCheckResult> runCribCheck({
    required double currentAppVolume,
    Duration duration = const Duration(seconds: 3),
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'sampleDecibels',
        {'durationMs': duration.inMilliseconds},
      );
      if (raw == null) {
        return const DecibelCheckResult(
          errorMessage: 'Unable to read microphone input.',
        );
      }
      if (raw['permissionDenied'] == true) {
        return const DecibelCheckResult(
          permissionDenied: true,
          errorMessage:
              'Microphone access is needed only while running the 3-second Crib Check.',
        );
      }
      final samplesRaw = (raw['samples'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          <double>[];
      if (samplesRaw.isNotEmpty) {
        return DecibelCheckResult(
          reading: _estimator.summarizeWindow(
            windowDbASamples: samplesRaw,
            currentAppVolume: currentAppVolume,
          ),
        );
      }
      final avg = (raw['averageDbA'] as num?)?.toDouble();
      if (avg == null) {
        return const DecibelCheckResult(
          errorMessage: 'No microphone audio was captured. Please try again.',
        );
      }
      final peak = (raw['peakDbA'] as num?)?.toDouble() ?? avg;
      return DecibelCheckResult(
        reading: DecibelReading(
          averageDbA: avg,
          peakDbA: peak,
          zone: _estimator.classifyZone(avg),
          recommendedMaxVolume: _estimator.recommendedVolumeForSafeTarget(
            currentVolume: currentAppVolume,
            measuredDbA: avg,
          ),
          measuredAt: DateTime.now(),
        ),
      );
    } on MissingPluginException {
      return const DecibelCheckResult(
        errorMessage: 'Microphone sampling is available on iOS and Android devices.',
      );
    } on PlatformException catch (e) {
      return DecibelCheckResult(
        errorMessage: e.message ?? 'Could not complete decibel check.',
      );
    }
  }
}
