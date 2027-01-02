import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shushbaby/dsp/noise_synthesizer.dart';
import 'package:shushbaby/models/sound_profile.dart';

double _rms(List<double> samples) {
  var sum = 0.0;
  for (final s in samples) {
    sum += s * s;
  }
  return math.sqrt(sum / samples.length);
}

double _meanAbsDelta(List<double> samples) {
  var sum = 0.0;
  for (var i = 1; i < samples.length; i++) {
    sum += (samples[i] - samples[i - 1]).abs();
  }
  return sum / (samples.length - 1);
}

void main() {
  group('NoiseSynthesizer', () {
    test('generates bounded, non-silent PCM across all built-in sounds', () {
      for (final sound in BuiltInSound.values) {
        final synth = NoiseSynthesizer(seed: 42);
        final samples = synth.generate(sound, 44100);

        expect(samples.length, 44100);
        for (final s in samples) {
          expect(s.isFinite, isTrue);
          expect(s, inInclusiveRange(-1.0, 1.0));
        }

        final rms = _rms(samples);
        expect(rms, greaterThan(0.02), reason: '${sound.id} should be audible');
        expect(rms, lessThan(0.35), reason: '${sound.id} should stay gentle');
      }
    });

    test('brown noise has smoother sample-to-sample transitions than white noise', () {
      final brown = NoiseSynthesizer(seed: 7).generate(BuiltInSound.brownNoise, 22050);
      final white = NoiseSynthesizer(seed: 7).generate(BuiltInSound.whiteNoise, 22050);

      expect(_meanAbsDelta(brown), lessThan(_meanAbsDelta(white) * 0.4));
    });

    test('consecutive chunks remain continuous with no boundary reset', () {
      final synth = NoiseSynthesizer(seed: 99);
      final first = synth.generate(BuiltInSound.brownNoise, 4096);
      final second = synth.generate(BuiltInSound.brownNoise, 4096);

      final seamJump = (second.first - first.last).abs();
      expect(seamJump, lessThan(0.15));
    });

    test('generateMix produces bounded, audible equal-power blend', () {
      final synth = NoiseSynthesizer(seed: 123);
      final samples = synth.generateMix(
        BuiltInSound.brownNoise,
        BuiltInSound.rain,
        0.5,
        44100,
      );

      expect(samples.length, 44100);
      for (final s in samples) {
        expect(s.isFinite, isTrue);
        expect(s, inInclusiveRange(-1.0, 1.0));
      }
      final rms = _rms(samples);
      expect(rms, greaterThan(0.05));
      expect(rms, lessThan(0.35));
    });
  });
}
