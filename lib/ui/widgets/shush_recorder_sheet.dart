import 'package:material_ui/material_ui.dart';

import '../../models/sound_profile.dart';
import '../../state/shushbaby_controller.dart';
import '../../theme/shushbaby_theme.dart';

/// On-device "Record Your Shush" bottom sheet (PRD FR-7).
/// Supports up to 3 local slots with hold-to-record (3-10s), automatic
/// silence trimming + equal-power crossfade looping, brown-noise blend toggle,
/// and one-tap deletion.
class ShushRecorderSheet extends StatefulWidget {
  const ShushRecorderSheet({
    super.key,
    required this.controller,
  });

  final ShushBabyController controller;

  @override
  State<ShushRecorderSheet> createState() => _ShushRecorderSheetState();
}

class _ShushRecorderSheetState extends State<ShushRecorderSheet> {
  String _selectedSlotId = 'custom_shush_0';
  String? _statusMessage;

  Future<void> _beginRecord() async {
    setState(() => _statusMessage = 'Recording... hold for 3-10 seconds');
    final started = await widget.controller.startShushRecording(_selectedSlotId);
    if (!started && mounted) {
      setState(
        () => _statusMessage =
            'Microphone access is needed to record your shush. Audio stays strictly on this phone.',
      );
    }
  }

  Future<void> _finishRecord() async {
    if (!widget.controller.isRecordingShush) return;
    final saved = await widget.controller.stopShushRecording();
    if (!mounted) return;
    setState(() {
      _statusMessage = saved
          ? 'Saved seamless crossfade loop! Tap Play to preview.'
          : 'Hold a little longer (at least 3 seconds) to capture a smooth loop.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final activeSlot = widget.controller.findShushSlot(_selectedSlotId) ??
            widget.controller.shushSlots.first;
        final isRecording = widget.controller.isRecordingShush;

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ShushBabyColors.cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Record Your Shush',
                  style: TextStyle(
                    color: ShushBabyColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Record 3-10 seconds of your own voice or humming. ShushBaby automatically trims silence, crossfades the loop seamlessly, and stores it only on this device.',
                  style: TextStyle(
                    color: ShushBabyColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: widget.controller.shushSlots.map((slot) {
                    final selected = slot.slotId == _selectedSlotId;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: GestureDetector(
                          onTap: isRecording
                              ? null
                              : () => setState(() {
                                    _selectedSlotId = slot.slotId;
                                    _statusMessage = null;
                                  }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected
                                  ? ShushBabyColors.primaryRed.withValues(alpha: 0.28)
                                  : ShushBabyColors.cardSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? ShushBabyColors.primaryRed
                                    : ShushBabyColors.cardBorder,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  slot.label,
                                  style: const TextStyle(
                                    color: ShushBabyColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  slot.hasRecording
                                      ? '${slot.durationSeconds.toStringAsFixed(1)}s'
                                      : 'Empty',
                                  style: const TextStyle(
                                    color: ShushBabyColors.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Semantics(
                    label: 'Hold to record ${activeSlot.label} for 3 to 10 seconds',
                    button: true,
                    child: GestureDetector(
                      onTapDown: (_) => _beginRecord(),
                      onTapUp: (_) => _finishRecord(),
                      onTapCancel: _finishRecord,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 116,
                        height: 116,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isRecording
                              ? ShushBabyColors.primaryRed.withValues(alpha: 0.35)
                              : ShushBabyColors.cardSurface,
                          border: Border.all(
                            color: isRecording
                                ? ShushBabyColors.primaryRed
                                : ShushBabyColors.cardBorder,
                            width: isRecording ? 3 : 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isRecording ? Icons.mic_rounded : Icons.mic_none_rounded,
                              size: 34,
                              color: ShushBabyColors.textPrimary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isRecording
                                  ? '${widget.controller.recordingElapsedSeconds}s / 10s'
                                  : 'Hold to Record',
                              style: const TextStyle(
                                color: ShushBabyColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      _statusMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ShushBabyColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                if (activeSlot.hasRecording) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ShushBabyColors.cardSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: ShushBabyColors.cardBorder),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Blend with faint Brown Noise',
                            style: TextStyle(
                              color: ShushBabyColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: const Text(
                            'Adds a gentle womb rumble underneath your voice',
                            style: TextStyle(
                              color: ShushBabyColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          value: activeSlot.blendWithBrownNoise,
                          onChanged: (v) => widget.controller
                              .toggleShushBrownBlend(activeSlot.slotId, v),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: ShushBabyColors.textPrimary,
                                  side: const BorderSide(
                                    color: ShushBabyColors.primaryRed,
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: () {
                                  widget.controller.selectSound(
                                    SoundSelection.customShush(activeSlot.slotId),
                                  );
                                },
                                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                label: const Text('Play Loop'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ShushBabyColors.textSecondary,
                                side: const BorderSide(
                                  color: ShushBabyColors.cardBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () => widget.controller
                                  .deleteShushRecording(activeSlot.slotId),
                              icon: const Icon(Icons.delete_outline_rounded, size: 18),
                              label: const Text('Delete'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
