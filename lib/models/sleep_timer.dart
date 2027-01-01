/// Sleep timer options with a gentle 5-minute fade-out so audio never cuts off abruptly.
enum SleepTimerPreset {
  thirtyMinutes(
    id: '30m',
    label: '30 min',
    duration: Duration(minutes: 30),
  ),
  oneHour(
    id: '1h',
    label: '1 hr',
    duration: Duration(hours: 1),
  ),
  twoHours(
    id: '2h',
    label: '2 hr',
    duration: Duration(hours: 2),
  ),
  allNight(
    id: 'all_night',
    label: 'All Night',
    duration: null,
  );

  const SleepTimerPreset({
    required this.id,
    required this.label,
    required this.duration,
  });

  final String id;
  final String label;
  final Duration? duration;

  /// Smooth fade-out window at the end of a timed session (5 minutes per PRD FR-3).
  static const Duration fadeOutWindow = Duration(minutes: 5);

  static SleepTimerPreset fromId(String? id) {
    return SleepTimerPreset.values.firstWhere(
      (preset) => preset.id == id,
      orElse: () => SleepTimerPreset.allNight,
    );
  }
}
