/// Pediatric safe-listening guidance zones for white noise measured near the crib.
enum DecibelSafetyZone {
  safe(
    title: 'Safe for Sleep',
    guidance: 'Good level for sleep (~50 dB or lower at the crib).',
  ),
  caution(
    title: 'A Bit Loud',
    guidance:
        'Consider lowering the volume slightly or moving the phone farther from the crib.',
  ),
  tooLoud(
    title: 'Too Loud for Baby\'s Ears',
    guidance:
        'Lower the volume and place the device across the room, never inside the crib.',
  );

  const DecibelSafetyZone({
    required this.title,
    required this.guidance,
  });

  final String title;
  final String guidance;
}

/// Snapshot returned from the on-device 3-second Crib Decibel Check.
class DecibelReading {
  const DecibelReading({
    required this.averageDbA,
    required this.peakDbA,
    required this.zone,
    required this.recommendedMaxVolume,
    required this.measuredAt,
  });

  final double averageDbA;
  final double peakDbA;
  final DecibelSafetyZone zone;

  /// Suggested normalized app volume [0.0, 1.0] to keep crib loudness <= 50 dBA.
  final double recommendedMaxVolume;
  final DateTime measuredAt;

  static const double safeThresholdDbA = 50.0;
  static const double cautionThresholdDbA = 60.0;
}
