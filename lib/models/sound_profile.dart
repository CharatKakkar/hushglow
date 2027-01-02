/// Categories used to organize the built-in sleep sound library.
enum SoundCategory {
  noise(label: 'Noise'),
  wombAndShush(label: 'Womb & Shush'),
  nature(label: 'Nature'),
  homeAndTravel(label: 'Home & Travel');

  const SoundCategory({required this.label});

  final String label;
}

/// Sound profiles supported by ShushBaby's real-time DSP engine and custom sound tools.
enum BuiltInSound {
  brownNoise(
    id: 'brown_noise',
    label: 'Brown Noise',
    subtitle: 'Deep, warm womb-like rumble',
    category: SoundCategory.noise,
  ),
  pinkNoise(
    id: 'pink_noise',
    label: 'Pink Noise',
    subtitle: 'Balanced, softer than white noise',
    category: SoundCategory.noise,
  ),
  whiteNoise(
    id: 'white_noise',
    label: 'White Noise',
    subtitle: 'Classic steady static',
    category: SoundCategory.noise,
  ),
  greenNoise(
    id: 'green_noise',
    label: 'Green Noise',
    subtitle: 'Warm mid-tone nature static',
    category: SoundCategory.noise,
  ),
  softShush(
    id: 'soft_shush',
    label: 'Soft Shush',
    subtitle: 'Rhythmic, filtered shushing',
    category: SoundCategory.wombAndShush,
  ),
  womb(
    id: 'womb',
    label: 'Womb',
    subtitle: 'Deep muffled rumble + heartbeat',
    category: SoundCategory.wombAndShush,
  ),
  heartbeat(
    id: 'heartbeat',
    label: 'Heartbeat',
    subtitle: 'Calm lub-dub, like in the womb',
    category: SoundCategory.wombAndShush,
  ),
  ocean(
    id: 'ocean_waves',
    label: 'Ocean Waves',
    subtitle: 'Slow rolling surf',
    category: SoundCategory.nature,
  ),
  rain(
    id: 'gentle_rain',
    label: 'Gentle Rain',
    subtitle: 'Steady soft rainfall',
    category: SoundCategory.nature,
  ),
  rainThunder(
    id: 'rain_thunder',
    label: 'Rain & Thunder',
    subtitle: 'Soft rain with distant gentle rumbles',
    category: SoundCategory.nature,
  ),
  wind(
    id: 'soft_wind',
    label: 'Soft Wind',
    subtitle: 'Gentle breeze that swells and fades',
    category: SoundCategory.nature,
  ),
  brook(
    id: 'babbling_brook',
    label: 'Babbling Brook',
    subtitle: 'Soft flowing stream',
    category: SoundCategory.nature,
  ),
  campfire(
    id: 'campfire',
    label: 'Crackling Fire',
    subtitle: 'Warm hearth glow with gentle crackles',
    category: SoundCategory.nature,
  ),
  fan(
    id: 'fan_hum',
    label: 'Fan',
    subtitle: 'Smooth airflow with a low hum',
    category: SoundCategory.homeAndTravel,
  ),
  hairDryer(
    id: 'hair_dryer',
    label: 'Hair Dryer',
    subtitle: 'Bright, steady whoosh',
    category: SoundCategory.homeAndTravel,
  ),
  carRide(
    id: 'car_ride',
    label: 'Car Ride',
    subtitle: 'Steady cabin hum & gentle road rumble',
    category: SoundCategory.homeAndTravel,
  ),
  trainRide(
    id: 'train_ride',
    label: 'Train Ride',
    subtitle: 'Soft coach rumble & rhythmic track pulse',
    category: SoundCategory.homeAndTravel,
  ),
  washingMachine(
    id: 'washing_machine',
    label: 'Washing Machine',
    subtitle: 'Rhythmic tumbling swish & low hum',
    category: SoundCategory.homeAndTravel,
  );

  const BuiltInSound({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.category,
  });

  final String id;
  final String label;
  final String subtitle;
  final SoundCategory category;

  static List<BuiltInSound> byCategory(SoundCategory category) =>
      values.where((s) => s.category == category).toList(growable: false);

  static BuiltInSound? tryFromId(String id) {
    for (final sound in BuiltInSound.values) {
      if (sound.id == id) return sound;
    }
    return null;
  }
}

/// Identifies a built-in synthesized noise profile, a user-recorded or imported
/// on-device custom loop (`custom_shush_*`), or a custom blend of two built-in
/// sounds (`custom_mix_*`).
class SoundSelection {
  const SoundSelection.builtIn(this.builtIn)
      : customSlotId = null,
        customMixId = null;

  const SoundSelection.customShush(String slotId)
      : builtIn = null,
        customSlotId = slotId,
        customMixId = null;

  const SoundSelection.customMix(String mixId)
      : builtIn = null,
        customSlotId = null,
        customMixId = mixId;

  final BuiltInSound? builtIn;
  final String? customSlotId;
  final String? customMixId;

  bool get isCustomShush => customSlotId != null;
  bool get isCustomMix => customMixId != null;
  bool get isCustom => isCustomShush || isCustomMix;

  String get id => isCustomShush
      ? customSlotId!
      : (isCustomMix ? customMixId! : builtIn!.id);

  String labelWithCustomName(String? customLabel) {
    if (isCustomShush) {
      return customLabel ?? 'My Shush';
    }
    if (isCustomMix) {
      return customLabel ?? 'Custom Mix';
    }
    return builtIn!.label;
  }

  static SoundSelection fromId(String? id) {
    if (id != null && id.startsWith('custom_shush_')) {
      return SoundSelection.customShush(id);
    }
    if (id != null && id.startsWith('custom_mix_')) {
      return SoundSelection.customMix(id);
    }
    final builtIn = id == null ? null : BuiltInSound.tryFromId(id);
    return SoundSelection.builtIn(builtIn ?? BuiltInSound.brownNoise);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SoundSelection && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
