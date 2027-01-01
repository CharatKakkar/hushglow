/// Sound profiles supported by ShushBaby's real-time DSP engine and custom Shush looper.
enum BuiltInSound {
  brownNoise(
    id: 'brown_noise',
    label: 'Brown Noise',
    subtitle: 'Deep, warm womb-like rumble',
  ),
  pinkNoise(
    id: 'pink_noise',
    label: 'Pink Noise',
    subtitle: 'Balanced, softer than white noise',
  ),
  whiteNoise(
    id: 'white_noise',
    label: 'White Noise',
    subtitle: 'Classic steady static',
  ),
  softShush(
    id: 'soft_shush',
    label: 'Soft Shush',
    subtitle: 'Rhythmic, filtered shushing',
  );

  const BuiltInSound({
    required this.id,
    required this.label,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String subtitle;

  static BuiltInSound? tryFromId(String id) {
    for (final sound in BuiltInSound.values) {
      if (sound.id == id) return sound;
    }
    return null;
  }
}

/// Identifies either a built-in synthesized noise profile or a user-recorded
/// on-device custom Shush loop slot (`custom_shush_0` .. `custom_shush_2`).
class SoundSelection {
  const SoundSelection.builtIn(this.builtIn) : customSlotId = null;

  const SoundSelection.customShush(String slotId)
      : builtIn = null,
        customSlotId = slotId;

  final BuiltInSound? builtIn;
  final String? customSlotId;

  bool get isCustomShush => customSlotId != null;

  String get id => isCustomShush ? customSlotId! : builtIn!.id;

  String labelWithCustomName(String? customLabel) {
    if (isCustomShush) {
      return customLabel ?? 'My Shush';
    }
    return builtIn!.label;
  }

  static SoundSelection fromId(String? id) {
    if (id != null && id.startsWith('custom_shush_')) {
      return SoundSelection.customShush(id);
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
