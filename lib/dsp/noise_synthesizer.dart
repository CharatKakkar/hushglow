import 'dart:math' as math;
import 'dart:typed_data';

import '../models/sound_profile.dart';

/// Pure-Dart real-time noise DSP engine mirroring the native iOS (AVAudioEngine)
/// and Android (AudioTrack) synthesizers. Produces seamless, mathematically
/// continuous buffers with zero loop clicks and matched perceptual loudness.
class NoiseSynthesizer {
  NoiseSynthesizer({
    this.sampleRate = 44100,
    int? seed,
  }) : _rng = math.Random(seed);

  final int sampleRate;
  final math.Random _rng;

  // Paul Kellet pink noise filter state
  double _b0 = 0.0;
  double _b1 = 0.0;
  double _b2 = 0.0;
  double _b3 = 0.0;
  double _b4 = 0.0;
  double _b5 = 0.0;
  double _b6 = 0.0;

  // Leaky-integrator brown noise state
  double _brownLast = 0.0;

  // Soft-shush low-pass filter & rhythmic envelope phase
  double _shushLp = 0.0;
  double _shushHpPrevIn = 0.0;
  double _shushHpPrevOut = 0.0;
  double _shushPhase = 0.0;

  void reset() {
    _b0 = _b1 = _b2 = _b3 = _b4 = _b5 = _b6 = 0.0;
    _brownLast = 0.0;
    _shushLp = 0.0;
    _shushHpPrevIn = 0.0;
    _shushHpPrevOut = 0.0;
    _shushPhase = 0.0;
  }

  /// Generates [frameCount] normalized PCM samples in [-1.0, 1.0].
  Float64List generate(BuiltInSound sound, int frameCount) {
    final buffer = Float64List(frameCount);
    switch (sound) {
      case BuiltInSound.whiteNoise:
        _fillWhite(buffer);
      case BuiltInSound.pinkNoise:
        _fillPink(buffer);
      case BuiltInSound.brownNoise:
        _fillBrown(buffer);
      case BuiltInSound.softShush:
        _fillSoftShush(buffer);
    }
    return buffer;
  }

  double _nextUniform() => _rng.nextDouble() * 2.0 - 1.0;

  void _fillWhite(Float64List out) {
    // Scaled gently so RMS (~0.15) matches pink & brown profiles.
    const gain = 0.26;
    for (var i = 0; i < out.length; i++) {
      out[i] = _nextUniform() * gain;
    }
  }

  void _fillPink(Float64List out) {
    // Paul Kellet's economy pink filter (-3 dB/octave).
    const gain = 0.048;
    for (var i = 0; i < out.length; i++) {
      final white = _nextUniform();
      _b0 = 0.99886 * _b0 + white * 0.0555179;
      _b1 = 0.99332 * _b1 + white * 0.0750759;
      _b2 = 0.96900 * _b2 + white * 0.1538520;
      _b3 = 0.86650 * _b3 + white * 0.3104856;
      _b4 = 0.55000 * _b4 + white * 0.5329522;
      _b5 = -0.7616 * _b5 - white * 0.0168980;
      final pink = _b0 + _b1 + _b2 + _b3 + _b4 + _b5 + _b6 + white * 0.5362;
      _b6 = white * 0.115926;
      out[i] = (pink * gain).clamp(-0.98, 0.98);
    }
  }

  void _fillBrown(Float64List out) {
    // Leaky integrator (-6 dB/octave) with gentle warmth and DC damping.
    const leak = 0.988;
    const step = 0.045;
    const gain = 0.82;
    for (var i = 0; i < out.length; i++) {
      final white = _nextUniform();
      _brownLast = (_brownLast * leak) + (white * step);
      _brownLast = _brownLast.clamp(-1.0, 1.0);
      out[i] = (_brownLast * gain).clamp(-0.98, 0.98);
    }
  }

  void _fillSoftShush(Float64List out) {
    // Rhythmic parent-like "shhhh" (~2.2s cycle = ~0.45 Hz) using soft band-passed breath.
    final phaseInc = (2.0 * math.pi * 0.45) / sampleRate;
    const lpAlpha = 0.24;
    const hpAlpha = 0.92;
    const gain = 0.42;

    for (var i = 0; i < out.length; i++) {
      final white = _nextUniform();
      // High-pass removes muddy rumble, low-pass removes harsh hiss.
      final hp = hpAlpha * (_shushHpPrevOut + white - _shushHpPrevIn);
      _shushHpPrevIn = white;
      _shushHpPrevOut = hp;

      _shushLp = _shushLp + lpAlpha * (hp - _shushLp);

      // Gentle breathing envelope: stays warm in trough (0.28) and rises smoothly to 1.0.
      final wave = 0.5 - 0.5 * math.cos(_shushPhase);
      final envelope = 0.28 + 0.72 * math.pow(wave, 1.35);
      _shushPhase += phaseInc;
      if (_shushPhase >= 2.0 * math.pi) {
        _shushPhase -= 2.0 * math.pi;
      }

      out[i] = (_shushLp * envelope * gain).clamp(-0.98, 0.98);
    }
  }
}
