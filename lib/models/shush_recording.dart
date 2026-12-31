/// Metadata for a user-recorded on-device custom Shush loop slot.
/// Supports up to 3 local slots (e.g., Mom, Dad, Hum) per PRD FR-7.
class ShushRecordingSlot {
  const ShushRecordingSlot({
    required this.slotId,
    required this.label,
    required this.hasRecording,
    this.durationSeconds = 0.0,
    this.filePath,
    this.blendWithBrownNoise = false,
  });

  final String slotId;
  final String label;
  final bool hasRecording;
  final double durationSeconds;
  final String? filePath;
  final bool blendWithBrownNoise;

  ShushRecordingSlot copyWith({
    String? label,
    bool? hasRecording,
    double? durationSeconds,
    String? filePath,
    bool clearFilePath = false,
    bool? blendWithBrownNoise,
  }) {
    return ShushRecordingSlot(
      slotId: slotId,
      label: label ?? this.label,
      hasRecording: hasRecording ?? this.hasRecording,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      blendWithBrownNoise: blendWithBrownNoise ?? this.blendWithBrownNoise,
    );
  }

  Map<String, dynamic> toJson() => {
        'slotId': slotId,
        'label': label,
        'hasRecording': hasRecording,
        'durationSeconds': durationSeconds,
        'filePath': filePath,
        'blendWithBrownNoise': blendWithBrownNoise,
      };

  static ShushRecordingSlot fromJson(
    Map<String, dynamic> json,
    ShushRecordingSlot fallback,
  ) {
    return ShushRecordingSlot(
      slotId: (json['slotId'] as String?) ?? fallback.slotId,
      label: (json['label'] as String?) ?? fallback.label,
      hasRecording: (json['hasRecording'] as bool?) ?? false,
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble() ?? 0.0,
      filePath: json['filePath'] as String?,
      blendWithBrownNoise: (json['blendWithBrownNoise'] as bool?) ?? false,
    );
  }

  static List<ShushRecordingSlot> defaultSlots() => const [
        ShushRecordingSlot(
          slotId: 'custom_shush_0',
          label: 'Mom Shush',
          hasRecording: false,
        ),
        ShushRecordingSlot(
          slotId: 'custom_shush_1',
          label: 'Dad Shush',
          hasRecording: false,
        ),
        ShushRecordingSlot(
          slotId: 'custom_shush_2',
          label: 'Gentle Hum',
          hasRecording: false,
        ),
      ];
}
