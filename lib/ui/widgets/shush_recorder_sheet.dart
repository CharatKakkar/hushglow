import 'package:material_ui/material_ui.dart';

import '../../models/sound_profile.dart';
import '../../state/hushglow_controller.dart';
import '../../theme/hushglow_theme.dart';

/// On-device "Record Your Shush" bottom sheet (PRD FR-7).
/// Supports up to 3 local slots with hold-to-record (3-10s), automatic
/// silence trimming + equal-power crossfade looping, brown-noise blend toggle,
/// and one-tap deletion.
class ShushRecorderSheet extends StatefulWidget {
  const ShushRecorderSheet({
    super.key,
    required this.controller,
  });

  final HushGlowController controller;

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
                      color: HushGlowColors.cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Record Your Shush',
                  style: TextStyle(
                    color: HushGlowColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Record 3-10 seconds of your own voice or humming. HushGlow automatically trims silence, crossfades the loop seamlessly, and stores it only on this device.',
                  style: TextStyle(
                    color: HushGlowColors.textSecondary,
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
                                  ? HushGlowColors.primaryRed.withValues(alpha: 0.28)
                                  : HushGlowColors.cardSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? HushGlowColors.primaryRed
                                    : HushGlowColors.cardBorder,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  slot.label,
                                  style: const TextStyle(
                                    color: HushGlowColors.textPrimary,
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
                                    color: HushGlowColors.textMuted,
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
                              ? HushGlowColors.primaryRed.withValues(alpha: 0.35)
                              : HushGlowColors.cardSurface,
                          border: Border.all(
                            color: isRecording
                                ? HushGlowColors.primaryRed
                                : HushGlowColors.cardBorder,
                            width: isRecording ? 3 : 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isRecording ? Icons.mic_rounded : Icons.mic_none_rounded,
                              size: 34,
                              color: HushGlowColors.textPrimary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isRecording
                                  ? '${widget.controller.recordingElapsedSeconds}s / 10s'
                                  : 'Hold to Record',
                              style: const TextStyle(
                                color: HushGlowColors.textPrimary,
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
                        color: HushGlowColors.textSecondary,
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
                      color: HushGlowColors.cardSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: HushGlowColors.cardBorder),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Blend with faint Brown Noise',
                            style: TextStyle(
                              color: HushGlowColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: const Text(
                            'Adds a gentle womb rumble underneath your voice',
                            style: TextStyle(
                              color: HushGlowColors.textMuted,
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
                                  foregroundColor: HushGlowColors.textPrimary,
                                  side: const BorderSide(
                                    color: HushGlowColors.primaryRed,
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
                                foregroundColor: HushGlowColors.textSecondary,
                                side: const BorderSide(
                                  color: HushGlowColors.cardBorder,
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
