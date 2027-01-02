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
  })  : _primary = _VoiceDsp(sampleRate, math.Random(seed)),
        _secondary = _VoiceDsp(
          sampleRate,
          math.Random(seed == null ? null : seed ^ 0x5A5A5A5A),
        );

  final int sampleRate;
  final _VoiceDsp _primary;
  final _VoiceDsp _secondary;

  void reset() {
    _primary.reset();
    _secondary.reset();
  }

  /// Generates [frameCount] normalized PCM samples in [-1.0, 1.0].
  Float64List generate(BuiltInSound sound, int frameCount) {
    final buffer = Float64List(frameCount);
    for (var i = 0; i < frameCount; i++) {
      buffer[i] = _primary.nextSample(sound);
    }
    return buffer;
  }

  /// Generates an equal-power blend of [primary] and [secondary] sounds.
  /// [balance] is in `[0.0, 1.0]` (0.0 = 100% primary, 1.0 = 100% secondary).
  Float64List generateMix(
    BuiltInSound primary,
    BuiltInSound secondary,
    double balance,
    int frameCount,
  ) {
    final b = balance.clamp(0.0, 1.0);
    final angle = b * (math.pi / 2.0);
    final w1 = math.cos(angle);
    final w2 = math.sin(angle);
    final buffer = Float64List(frameCount);
    for (var i = 0; i < frameCount; i++) {
      final s1 = _primary.nextSample(primary);
      final s2 = _secondary.nextSample(secondary);
      buffer[i] = (s1 * w1 + s2 * w2).clamp(-0.98, 0.98);
    }
    return buffer;
  }
}

class _VoiceDsp {
  _VoiceDsp(this.sampleRate, this._rng);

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

  // Band-pass & LFO state shared per voice
  double _lpA = 0.0;
  double _lpB = 0.0;
  double _lpC = 0.0;
  double _hpPrevIn = 0.0;
  double _hpPrevOut = 0.0;
  double _phaseA = 0.0;
  double _phaseB = 0.0;
  double _phaseC = 0.0;
  double _crackleEnv = 0.0;
  int _sampleCounter = 0;

  void reset() {
    _b0 = _b1 = _b2 = _b3 = _b4 = _b5 = _b6 = 0.0;
    _brownLast = 0.0;
    _lpA = _lpB = _lpC = 0.0;
    _hpPrevIn = _hpPrevOut = 0.0;
    _phaseA = _phaseB = _phaseC = 0.0;
    _crackleEnv = 0.0;
    _sampleCounter = 0;
  }

  double _nextUniform() => _rng.nextDouble() * 2.0 - 1.0;

  double _advancePhaseA(double hz) {
    _phaseA += (2.0 * math.pi * hz) / sampleRate;
    if (_phaseA >= 2.0 * math.pi) _phaseA -= 2.0 * math.pi;
    return _phaseA;
  }

  double _advancePhaseB(double hz) {
    _phaseB += (2.0 * math.pi * hz) / sampleRate;
    if (_phaseB >= 2.0 * math.pi) _phaseB -= 2.0 * math.pi;
    return _phaseB;
  }

  double _advancePhaseC(double hz) {
    _phaseC += (2.0 * math.pi * hz) / sampleRate;
    if (_phaseC >= 2.0 * math.pi) _phaseC -= 2.0 * math.pi;
    return _phaseC;
  }

  double nextSample(BuiltInSound sound) {
    switch (sound) {
      case BuiltInSound.whiteNoise:
        return _nextWhite();
      case BuiltInSound.pinkNoise:
        return _nextPink();
      case BuiltInSound.brownNoise:
        return _nextBrown();
      case BuiltInSound.greenNoise:
        return _nextGreen();
      case BuiltInSound.softShush:
        return _nextSoftShush();
      case BuiltInSound.ocean:
        return _nextOcean();
      case BuiltInSound.rain:
        return _nextRain();
      case BuiltInSound.rainThunder:
        return _nextRainThunder();
      case BuiltInSound.fan:
        return _nextFan();
      case BuiltInSound.hairDryer:
        return _nextHairDryer();
      case BuiltInSound.wind:
        return _nextWind();
      case BuiltInSound.brook:
        return _nextBrook();
      case BuiltInSound.campfire:
        return _nextCampfire();
      case BuiltInSound.carRide:
        return _nextCarRide();
      case BuiltInSound.trainRide:
        return _nextTrainRide();
      case BuiltInSound.washingMachine:
        return _nextWashingMachine();
      case BuiltInSound.heartbeat:
        return _nextHeartbeatBed();
      case BuiltInSound.womb:
        return _nextWomb();
    }
  }

  double _nextWhite() => _nextUniform() * 0.26;

  double _nextPink() {
    final white = _nextUniform();
    _b0 = 0.99886 * _b0 + white * 0.0555179;
    _b1 = 0.99332 * _b1 + white * 0.0750759;
    _b2 = 0.96900 * _b2 + white * 0.1538520;
    _b3 = 0.86650 * _b3 + white * 0.3104856;
    _b4 = 0.55000 * _b4 + white * 0.5329522;
    _b5 = -0.7616 * _b5 - white * 0.0168980;
    final pink = _b0 + _b1 + _b2 + _b3 + _b4 + _b5 + _b6 + white * 0.5362;
    _b6 = white * 0.115926;
    return (pink * 0.048).clamp(-0.98, 0.98);
  }

  double _nextBrown() {
    final white = _nextUniform();
    _brownLast = (_brownLast * 0.988 + white * 0.045).clamp(-1.0, 1.0);
    return (_brownLast * 0.82).clamp(-0.98, 0.98);
  }

  double _nextGreen() {
    // Mid-band nature noise (~250-1000 Hz): warm low-pass followed by gentle high-pass.
    final white = _nextUniform();
    _lpA += 0.14 * (white - _lpA);
    final hp = 0.965 * (_hpPrevOut + _lpA - _hpPrevIn);
    _hpPrevIn = _lpA;
    _hpPrevOut = hp;
    return (hp * 1.15).clamp(-0.98, 0.98);
  }

  double _nextSoftShush() {
    final white = _nextUniform();
    final hp = 0.92 * (_hpPrevOut + white - _hpPrevIn);
    _hpPrevIn = white;
    _hpPrevOut = hp;
    _lpA += 0.24 * (hp - _lpA);
    final wave = 0.5 - 0.5 * math.cos(_advancePhaseA(0.45));
    final env = 0.28 + 0.72 * math.pow(wave, 1.35);
    return (_lpA * env * 0.42).clamp(-0.98, 0.98);
  }

  double _nextOcean() {
    _lpA += 0.06 * (_nextUniform() - _lpA);
    final wave = 0.5 - 0.5 * math.cos(_advancePhaseA(0.11));
    final env = 0.35 + 0.65 * math.pow(wave, 1.5);
    return (_lpA * env * 2.6).clamp(-0.98, 0.98);
  }

  double _nextRain() {
    final white = _nextUniform();
    _lpA += 0.03 * (white - _lpA);
    return ((white - _lpA) * 0.28).clamp(-0.98, 0.98);
  }

  double _nextRainThunder() {
    final white = _nextUniform();
    _lpA += 0.04 * (white - _lpA);
    final rain = (white - _lpA) * 0.22;

    // Deep muffled distant thunder swell every ~16 seconds.
    _brownLast = (_brownLast * 0.992 + white * 0.035).clamp(-1.0, 1.0);
    _lpB += 0.015 * (_brownLast - _lpB);
    final s = math.sin(_advancePhaseA(1.0 / 16.0));
    final swell = s > 0 ? math.pow(s, 10.0).toDouble() : 0.0;
    final thunder = _lpB * swell * 2.2;
    return (rain + thunder).clamp(-0.98, 0.98);
  }

  double _nextFan() {
    _lpA += 0.12 * (_nextUniform() - _lpA);
    final hum = math.sin(_advancePhaseA(120.0)) * 0.03;
    return (_lpA * 1.6 + hum).clamp(-0.98, 0.98);
  }

  double _nextHairDryer() {
    _lpA += 0.35 * (_nextUniform() - _lpA);
    return (_lpA * 0.38 * 1.7).clamp(-0.98, 0.98);
  }

  double _nextWind() {
    _lpA += 0.03 * (_nextUniform() - _lpA);
    final slow = 0.5 - 0.5 * math.cos(_advancePhaseA(0.07));
    final gust = 0.5 - 0.5 * math.cos(_advancePhaseB(0.19));
    final env = 0.4 + 0.3 * slow + 0.3 * gust;
    return (_lpA * env * 4.5).clamp(-0.98, 0.98);
  }

  double _nextBrook() {
    final white = _nextUniform();
    _lpA += 0.16 * (white - _lpA);
    _lpB += 0.025 * (white - _lpB);
    _lpC += 0.38 * (white - _lpC);
    final flowMod = 0.78 + 0.22 * math.sin(_advancePhaseA(0.23));
    final rippleMod = 0.45 + 0.55 * (0.5 - 0.5 * math.cos(_advancePhaseB(0.85)));
    final flow = (_lpA - _lpB) * flowMod * 0.85;
    final trickle = (_lpC - _lpA) * rippleMod * 0.45;
    return (flow + trickle).clamp(-0.98, 0.98);
  }

  double _nextCampfire() {
    final white = _nextUniform();
    _brownLast = (_brownLast * 0.989 + white * 0.042).clamp(-1.0, 1.0);
    _lpA += 0.05 * (_brownLast - _lpA);
    _lpB += 0.22 * (white - _lpB);

    _crackleEnv *= 0.996;
    if (_rng.nextDouble() < 0.00045) {
      _crackleEnv = 0.18 + _rng.nextDouble() * 0.38;
    }
    final crackle = (white - _lpB) * _crackleEnv * 0.42;
    return (_lpA * 1.15 + crackle).clamp(-0.98, 0.98);
  }

  double _nextCarRide() {
    final white = _nextUniform();
    _brownLast = (_brownLast * 0.990 + white * 0.040).clamp(-1.0, 1.0);
    _lpA += 0.07 * (_brownLast - _lpA);
    _lpB += 0.22 * (white - _lpB);
    final sway = 0.92 + 0.08 * math.sin(_advancePhaseC(0.35));
    final hum = math.sin(_advancePhaseA(62.0)) * 0.025 +
        math.sin(_advancePhaseB(124.0)) * 0.012;
    return ((_lpA * 1.05 + _lpB * 0.28) * sway + hum).clamp(-0.98, 0.98);
  }

  double _nextTrainRide() {
    final white = _nextUniform();
    _brownLast = (_brownLast * 0.989 + white * 0.042).clamp(-1.0, 1.0);
    _lpA += 0.06 * (_brownLast - _lpA);
    _lpB += 0.18 * (white - _lpB);

    // Gentle "da-dum ... da-dum" rail track rhythm every 1.15 seconds.
    final cycle = (1.15 * sampleRate).round();
    final t = (_sampleCounter % cycle) / sampleRate;
    _sampleCounter++;
    double railThump(double dt) {
      if (dt < 0) return 0.0;
      return math.exp(-dt * 28.0) * math.sin(2.0 * math.pi * 72.0 * dt);
    }

    final pulse = (railThump(t) + 0.72 * railThump(t - 0.19)) * 0.24;
    return (_lpA * 0.95 + _lpB * 0.20 + pulse).clamp(-0.98, 0.98);
  }

  double _nextWashingMachine() {
    final white = _nextUniform();
    _brownLast = (_brownLast * 0.988 + white * 0.045).clamp(-1.0, 1.0);
    _lpA += 0.20 * (white - _lpA);
    _lpB += 0.02 * (_lpA - _lpB);
    final wave = 0.5 - 0.5 * math.cos(_advancePhaseA(0.55));
    final env = 0.42 + 0.58 * math.pow(wave, 1.4);
    final swish = (_lpA - _lpB) * env * 1.05;
    final motor = math.sin(_advancePhaseB(96.0)) * 0.03 + _brownLast * 0.22;
    return (swish + motor).clamp(-0.98, 0.98);
  }

  double _heartbeatSample() {
    // 75 bpm "lub-dub": two decaying low sine thumps per 0.8 s cycle.
    final cycle = (0.8 * sampleRate).round();
    final t = (_sampleCounter % cycle) / sampleRate;
    _sampleCounter++;
    double thump(double dt, double freq) {
      if (dt < 0) return 0.0;
      return math.exp(-dt * 26.0) * math.sin(2.0 * math.pi * freq * dt);
    }

    return (thump(t, 55) + 0.7 * thump(t - 0.28, 48)) * 0.7;
  }

  double _nextHeartbeatBed() {
    _lpA += 0.02 * (_nextUniform() - _lpA);
    return (_heartbeatSample() + _lpA * 0.8).clamp(-0.98, 0.98);
  }

  double _nextWomb() {
    _brownLast = (_brownLast * 0.988 + _nextUniform() * 0.045).clamp(-1.0, 1.0);
    _lpA += 0.08 * (_brownLast * 0.82 - _lpA);
    return (_lpA * 1.4 + _heartbeatSample() * 0.5).clamp(-0.98, 0.98);
  }
}
