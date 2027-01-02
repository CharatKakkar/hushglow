import 'sound_profile.dart';

/// A user-created custom blend of two built-in synthesized sounds.
/// Rendered in real time on-device with equal-power mixing (zero storage bloat).
class CustomSoundMix {
  const CustomSoundMix({
    required this.id,
    required this.label,
    required this.primarySound,
    required this.secondarySound,
    this.balance = 0.5,
  });

  final String id;
  final String label;
  final BuiltInSound primarySound;
  final BuiltInSound secondarySound;

  /// Blend ratio in `[0.0, 1.0]`: `0.0` = 100% primary, `0.5` = even blend,
  /// `1.0` = 100% secondary.
  final double balance;

  String get subtitle {
    final pPct = ((1.0 - balance) * 100).round();
    final sPct = (balance * 100).round();
    return '${primarySound.label} $pPct% + ${secondarySound.label} $sPct%';
  }

  CustomSoundMix copyWith({
    String? label,
    BuiltInSound? primarySound,
    BuiltInSound? secondarySound,
    double? balance,
  }) {
    return CustomSoundMix(
      id: id,
      label: label ?? this.label,
      primarySound: primarySound ?? this.primarySound,
      secondarySound: secondarySound ?? this.secondarySound,
      balance: (balance ?? this.balance).clamp(0.0, 1.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'primarySound': primarySound.id,
        'secondarySound': secondarySound.id,
        'balance': balance,
      };

  static CustomSoundMix? tryFromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final primaryId = json['primarySound'] as String?;
    final secondaryId = json['secondarySound'] as String?;
    if (id == null || id.isEmpty || primaryId == null || secondaryId == null) {
      return null;
    }
    final primary = BuiltInSound.tryFromId(primaryId) ?? BuiltInSound.brownNoise;
    final secondary = BuiltInSound.tryFromId(secondaryId) ?? BuiltInSound.rain;
    final label = (json['label'] as String?)?.trim();
    return CustomSoundMix(
      id: id,
      label: (label == null || label.isEmpty)
          ? '${primary.label} + ${secondary.label}'
          : label,
      primarySound: primary,
      secondarySound: secondary,
      balance: ((json['balance'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
    );
  }
}
