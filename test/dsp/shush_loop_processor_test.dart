import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shushbaby/dsp/shush_loop_processor.dart';

double _rms(Float64List samples) {
  var sum = 0.0;
  for (final s in samples) {
    sum += s * s;
  }
  return math.sqrt(sum / samples.length);
}

void main() {
  group('ShushLoopProcessor', () {
    const processor = ShushLoopProcessor(
      sampleRate: 44100,
      crossfadeMs: 400,
      targetRms: 0.14,
    );

    test('trimSilence strips leading and trailing dead air while keeping margin', () {
      final raw = Float64List(44100 * 4);
      // Put active tone only in middle [1.0s .. 3.0s]
      for (var i = 44100; i < 44100 * 3; i++) {
        raw[i] = 0.25 * math.sin(2 * math.pi * 220 * i / 44100);
      }

      final trimmed = processor.trimSilence(raw);
      expect(trimmed.length, lessThan(raw.length));
      // Should retain ~2.0s + 40ms padding
      expect(trimmed.length, closeTo(44100 * 2 + 1764, 200));
    });

    test('buildCrossfadeLoop eliminates click at loop wrap boundary', () {
      // Constant DC-like ramp that would click sharply without crossfade.
      const len = 44100 * 3;
      final raw = Float64List(len);
      for (var i = 0; i < len; i++) {
        raw[i] = -0.5 + (i / len); // -0.5 at head -> +0.5 at tail (1.0 jump!)
      }

      final looped = processor.buildCrossfadeLoop(raw);
      expect(looped.length, lessThan(raw.length));

      // Wrapping from last sample back to index 0 should now be seamless.
      final wrapJump = (looped.first - looped.last).abs();
      expect(wrapJump, lessThan(0.05));
    });

    test('normalizeLoudness brings quiet recording close to target RMS', () {
      final quiet = Float64List(22050);
      for (var i = 0; i < quiet.length; i++) {
        quiet[i] = 0.04 * math.sin(2 * math.pi * 300 * i / 44100);
      }

      final normalized = processor.normalizeLoudness(quiet);
      expect(_rms(normalized), closeTo(0.14, 0.02));
    });

    test('encodeWav16Bit produces a valid 44-byte RIFF WAVE PCM header', () {
      final samples = Float64List.fromList([0.0, 0.5, -0.5, 0.25]);
      final wav = processor.encodeWav16Bit(samples);

      expect(wav.length, 44 + samples.length * 2);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
      expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
    });
  });
}
