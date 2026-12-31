import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shushbaby/dsp/decibel_estimator.dart';
import 'package:shushbaby/models/decibel_reading.dart';

void main() {
  group('DecibelEstimator', () {
    const estimator = DecibelEstimator();

    test('classifies pediatric safe, caution, and too-loud zones accurately', () {
      expect(estimator.classifyZone(44.0), DecibelSafetyZone.safe);
      expect(estimator.classifyZone(50.0), DecibelSafetyZone.safe);
      expect(estimator.classifyZone(55.0), DecibelSafetyZone.caution);
      expect(estimator.classifyZone(60.0), DecibelSafetyZone.caution);
      expect(estimator.classifyZone(68.0), DecibelSafetyZone.tooLoud);
    });

    test('louder PCM signal produces higher estimated dBA', () {
      final quiet = List<double>.generate(
        2048,
        (i) => 0.005 * math.sin(2 * math.pi * 1000 * i / 44100),
      );
      final loud = List<double>.generate(
        2048,
        (i) => 0.25 * math.sin(2 * math.pi * 1000 * i / 44100),
      );

      expect(estimator.estimateDbA(loud), greaterThan(estimator.estimateDbA(quiet)));
    });

    test('recommendedVolumeForSafeTarget lowers volume when crib exceeds 50 dBA', () {
      final capped = estimator.recommendedVolumeForSafeTarget(
        currentVolume: 0.80,
        measuredDbA: 64.0,
      );
      expect(capped, lessThan(0.80));
      expect(capped, greaterThanOrEqualTo(0.08));

      final unchanged = estimator.recommendedVolumeForSafeTarget(
        currentVolume: 0.45,
        measuredDbA: 46.0,
      );
      expect(unchanged, closeTo(0.45, 0.001));
    });
  });
}
