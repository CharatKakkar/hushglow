import 'dart:ui';

/// Sleep-friendly nightlight color presets designed to minimize blue-light
/// glare and preserve night vision at 3 a.m.
enum LightPreset {
  deepRed(
    id: 'deep_red',
    label: 'Deep Red',
    description: 'Long-wavelength red glow for minimal melatonin disruption',
    baseColor: Color(0xFFFF1A1A),
    minColor: Color(0xFF1A0000),
    hasBreathingPulse: false,
  ),
  warmAmber(
    id: 'warm_amber',
    label: 'Warm Amber',
    description: 'Gentle amber warmth for night feeds',
    baseColor: Color(0xFFCC5500),
    minColor: Color(0xFF1A0900),
    hasBreathingPulse: false,
  ),
  softCandle(
    id: 'soft_candle',
    label: 'Soft Candle',
    description: 'Subtle breathing candlelight glow',
    baseColor: Color(0xFFFF8822),
    minColor: Color(0xFF1C0C00),
    hasBreathingPulse: true,
  ),
  blackout(
    id: 'blackout',
    label: 'Blackout',
    description: 'OLED true black while sound continues playing',
    baseColor: Color(0xFF000000),
    minColor: Color(0xFF000000),
    hasBreathingPulse: false,
  );

  const LightPreset({
    required this.id,
    required this.label,
    required this.description,
    required this.baseColor,
    required this.minColor,
    required this.hasBreathingPulse,
  });

  final String id;
  final String label;
  final String description;
  final Color baseColor;
  final Color minColor;
  final bool hasBreathingPulse;

  /// Scales the preset color smoothly with [brightness] in [0.0, 1.0].
  /// Uses a perceptually gentle gamma curve so low values stay genuinely dim.
  Color resolveColor(double brightness, {double pulseFactor = 1.0}) {
    if (this == LightPreset.blackout) {
      return const Color(0xFF000000);
    }
    final clamped = brightness.clamp(0.0, 1.0);
    if (clamped <= 0.001) {
      return const Color(0xFF000000);
    }
    // Gamma 1.8 gives finer control in the dimmest 0-30% range at 3 a.m.
    final curved = (clamped * clamped * 0.65 + clamped * 0.35) * pulseFactor;
    final t = curved.clamp(0.0, 1.0);
    return Color.lerp(minColor, baseColor, t) ?? minColor;
  }

  static LightPreset fromId(String? id) {
    return LightPreset.values.firstWhere(
      (preset) => preset.id == id,
      orElse: () => LightPreset.deepRed,
    );
  }
}
