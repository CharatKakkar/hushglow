import 'dart:math' as math;
import 'dart:typed_data';

/// Processes a 3-10 second parent-recorded shush/hum into a click-free,
/// loudness-matched seamless loop (PRD FR-7).
class ShushLoopProcessor {
  const ShushLoopProcessor({
    this.sampleRate = 44100,
    this.silenceThreshold = 0.015,
    this.crossfadeMs = 400,
    this.targetRms = 0.14,
  });

  final int sampleRate;
  final double silenceThreshold;
  final int crossfadeMs;
  final double targetRms;

  static const int minRecordingSeconds = 3;
  static const int maxRecordingSeconds = 10;

  /// End-to-end processing pipeline: trim silence -> equal-power crossfade loop -> normalize.
  Float64List process(Float64List rawSamples) {
    if (rawSamples.isEmpty) return Float64List(0);
    final trimmed = trimSilence(rawSamples);
    final looped = buildCrossfadeLoop(trimmed);
    return normalizeLoudness(looped);
  }

  /// Trims leading and trailing dead silence while preserving a tiny natural
  /// pad (~20 ms) so breaths aren't clipped sharply.
  Float64List trimSilence(Float64List samples) {
    if (samples.isEmpty) return Float64List(0);
    final padSamples = (sampleRate * 0.02).round();

    var start = 0;
    while (start < samples.length && samples[start].abs() < silenceThreshold) {
      start++;
    }
    if (start >= samples.length) {
      // Clip is entirely quiet; return original unmodified so callers can warn user.
      return Float64List.fromList(samples);
    }

    var end = samples.length - 1;
    while (end > start && samples[end].abs() < silenceThreshold) {
      end--;
    }

    final paddedStart = math.max(0, start - padSamples);
    final paddedEnd = math.min(samples.length, end + 1 + padSamples);
    return Float64List.sublistView(samples, paddedStart, paddedEnd);
  }

  /// Overlaps the tail of the clip onto the head using an equal-power
  /// cosine/sine crossfade (`cos^2 + sin^2 = 1`) so looping back to index 0
  /// has zero click, seam, or volume dip.
  Float64List buildCrossfadeLoop(Float64List samples) {
    if (samples.length < 4) return Float64List.fromList(samples);

    final desiredFade = (sampleRate * crossfadeMs / 1000.0).round();
    // Never crossfade more than 25% of the total clip length.
    final fadeSamples = math.min(desiredFade, samples.length ~/ 4);
    if (fadeSamples < 2) return Float64List.fromList(samples);

    final outputLength = samples.length - fadeSamples;
    final out = Float64List(outputLength);

    // Copy the untouched body.
    for (var i = fadeSamples; i < outputLength; i++) {
      out[i] = samples[i];
    }

    // Equal-power overlap of tail [outputLength..end] onto head [0..fadeSamples].
    for (var i = 0; i < fadeSamples; i++) {
      final t = i / fadeSamples; // 0.0 -> 1.0
      final angle = t * (math.pi / 2.0);
      final fadeIn = math.sin(angle);
      final fadeOut = math.cos(angle);

      final headSample = samples[i];
      final tailSample = samples[outputLength + i];
      out[i] = (headSample * fadeIn + tailSample * fadeOut).clamp(-0.98, 0.98);
    }

    return out;
  }

  /// Matches clip RMS loudness to [targetRms] with a soft peak limiter so
  /// switching from built-in brown/pink noise to a recorded shush never jumps in volume.
  Float64List normalizeLoudness(Float64List samples) {
    if (samples.isEmpty) return Float64List(0);

    var sumSq = 0.0;
    for (var i = 0; i < samples.length; i++) {
      sumSq += samples[i] * samples[i];
    }
    final rms = math.sqrt(sumSq / samples.length);
    if (rms < 1e-6) return Float64List.fromList(samples);

    // Cap gain boost at 6x (+15.5 dB) so mic noise floor isn't blown up.
    final gain = (targetRms / rms).clamp(0.1, 6.0);
    final out = Float64List(samples.length);

    for (var i = 0; i < samples.length; i++) {
      final scaled = samples[i] * gain;
      // Soft-clip limiter around +/-0.95 via tanh knee.
      if (scaled.abs() > 0.85) {
        final sign = scaled.isNegative ? -1.0 : 1.0;
        final excess = (scaled.abs() - 0.85) / 0.15;
        final limited = 0.85 + 0.10 * (1.0 - math.exp(-excess));
        out[i] = sign * limited;
      } else {
        out[i] = scaled;
      }
    }
    return out;
  }

  /// Encodes normalized mono PCM [-1.0, 1.0] into a standard 16-bit PCM WAV file.
  Uint8List encodeWav16Bit(Float64List samples) {
    const numChannels = 1;
    const bitsPerSample = 16;
    final dataSize = samples.length * 2;
    final fileSize = 36 + dataSize;
    final bytes = ByteData(44 + dataSize);

    void writeAscii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    bytes.setUint32(4, fileSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little); // PCM header size
    bytes.setUint16(20, 1, Endian.little); // PCM format
    bytes.setUint16(22, numChannels, Endian.little);
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(
      28,
      sampleRate * numChannels * (bitsPerSample ~/ 8),
      Endian.little,
    );
    bytes.setUint16(32, numChannels * (bitsPerSample ~/ 8), Endian.little);
    bytes.setUint16(34, bitsPerSample, Endian.little);
    writeAscii(36, 'data');
    bytes.setUint32(40, dataSize, Endian.little);

    var offset = 44;
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i].clamp(-1.0, 1.0);
      final pcm16 = (s * 32767.0).round().clamp(-32768, 32767);
      bytes.setInt16(offset, pcm16, Endian.little);
      offset += 2;
    }

    return bytes.buffer.asUint8List();
  }
}
