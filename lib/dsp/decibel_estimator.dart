import 'dart:math' as math;

import '../models/decibel_reading.dart';

/// On-device PCM-to-dBA approximate sound pressure estimator and safe-volume
/// calculator for the Crib Decibel Check (PRD FR-4).
///
/// Note: Smartphone microphones vary across devices and are not calibrated
/// laboratory SPL meters; readings are approximate guidance only.
class DecibelEstimator {
  const DecibelEstimator({
    this.calibrationOffsetDb = 96.0,
    this.minDbA = 25.0,
    this.maxDbA = 110.0,
  });

  /// Empirical offset mapping 0 dBFS (~1.0 RMS) to approximate SPL dBA.
  final double calibrationOffsetDb;
  final double minDbA;
  final double maxDbA;

  /// Computes root-mean-square amplitude of normalized PCM samples in [-1, 1].
  double computeRms(List<double> samples) {
    if (samples.isEmpty) return 0.0;
    var sumSq = 0.0;
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      sumSq += s * s;
    }
    return math.sqrt(sumSq / samples.length);
  }

  /// Estimates approximate A-weighted decibels (dBA) from normalized PCM frames.
  /// Applies a lightweight high-pass pre-emphasis filter to attenuate sub-100 Hz
  /// rumble that A-weighting discounts.
  double estimateDbA(List<double> samples) {
    if (samples.isEmpty) return minDbA;

    const alpha = 0.94;
    var prevIn = 0.0;
    var prevOut = 0.0;
    var sumSq = 0.0;

    for (var i = 0; i < samples.length; i++) {
      final x = samples[i];
      final y = alpha * (prevOut + x - prevIn);
      prevIn = x;
      prevOut = y;
      sumSq += y * y;
    }

    final rms = math.sqrt(sumSq / samples.length);
    if (rms <= 1e-7) return minDbA;

    final dbfs = 20.0 * (math.log(rms) / math.ln10);
    final estimated = dbfs + calibrationOffsetDb;
    return estimated.clamp(minDbA, maxDbA);
  }

  /// Classifies measured crib loudness into pediatric guidance zones.
  DecibelSafetyZone classifyZone(double dbA) {
    if (dbA <= DecibelReading.safeThresholdDbA) {
      return DecibelSafetyZone.safe;
    }
    if (dbA <= DecibelReading.cautionThresholdDbA) {
      return DecibelSafetyZone.caution;
    }
    return DecibelSafetyZone.tooLoud;
  }

  /// Computes the recommended normalized app volume [0.05, 1.0] to bring crib
  /// loudness safely below [targetDbA] (default 48 dBA, safely under 50 dBA).
  double recommendedVolumeForSafeTarget({
    required double currentVolume,
    required double measuredDbA,
    double targetDbA = 48.0,
  }) {
    final safeCurrent = currentVolume.clamp(0.05, 1.0);
    if (measuredDbA <= DecibelReading.safeThresholdDbA) {
      return safeCurrent;
    }
    final deltaDb = targetDbA - measuredDbA; // negative reduction in dB
    final linearScale = math.pow(10.0, deltaDb / 20.0).toDouble();
    return (safeCurrent * linearScale).clamp(0.08, safeCurrent);
  }

  /// Summarizes a 3-second window of dBA samples into a [DecibelReading].
  DecibelReading summarizeWindow({
    required List<double> windowDbASamples,
    required double currentAppVolume,
    DateTime? measuredAt,
  }) {
    if (windowDbASamples.isEmpty) {
      return DecibelReading(
        averageDbA: minDbA,
        peakDbA: minDbA,
        zone: DecibelSafetyZone.safe,
        recommendedMaxVolume: currentAppVolume.clamp(0.05, 1.0),
        measuredAt: measuredAt ?? DateTime.now(),
      );
    }

    var sum = 0.0;
    var peak = windowDbASamples.first;
    for (final v in windowDbASamples) {
      sum += v;
      if (v > peak) peak = v;
    }
    final avg = sum / windowDbASamples.length;
    return DecibelReading(
      averageDbA: avg,
      peakDbA: peak,
      zone: classifyZone(avg),
      recommendedMaxVolume: recommendedVolumeForSafeTarget(
        currentVolume: currentAppVolume,
        measuredDbA: avg,
      ),
      measuredAt: measuredAt ?? DateTime.now(),
    );
  }
}
