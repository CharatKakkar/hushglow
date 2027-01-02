import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/custom_sound_mix.dart';
import '../../models/shush_recording.dart';
import '../../models/sleep_timer.dart';
import '../../models/sound_profile.dart';
import '../../state/shushbaby_controller.dart';
import '../../theme/shushbaby_theme.dart';

enum _SoundFilter {
  all('All'),
  custom('My Sounds'),
  noise('Noise'),
  womb('Womb'),
  nature('Nature'),
  home('Home');

  const _SoundFilter(this.label);
  final String label;
}

/// Dim bottom sheet for choosing synthesized sounds, saved Custom Shush slots,
/// imported audio files, custom 2-sound mixes, and the sleep fade-out timer.
class SoundPickerSheet extends StatefulWidget {
  const SoundPickerSheet({
    super.key,
    required this.controller,
    required this.onOpenShushRecorder,
    required this.onOpenSaveToMode,
    required this.onOpenCustomMix,
  });

  final ShushBabyController controller;
  final VoidCallback onOpenShushRecorder;
  final VoidCallback onOpenSaveToMode;
  final ValueChanged<CustomSoundMix?> onOpenCustomMix;

  @override
  State<SoundPickerSheet> createState() => _SoundPickerSheetState();
}

class _SoundPickerSheetState extends State<SoundPickerSheet> {
  _SoundFilter _filter = _SoundFilter.all;
  bool _isImporting = false;

  static String _formatDuration(double seconds) {
    final total = seconds.round();
    final m = total ~/ 60;
    final s = total % 60;
    return m > 0 ? '${m}m ${s}s' : '${s}s';
  }

  static IconData _iconForSound(BuiltInSound sound) {
    switch (sound) {
      case BuiltInSound.brownNoise:
      case BuiltInSound.pinkNoise:
      case BuiltInSound.whiteNoise:
      case BuiltInSound.greenNoise:
        return Icons.graphic_eq_rounded;
      case BuiltInSound.softShush:
        return Icons.record_voice_over_outlined;
      case BuiltInSound.heartbeat:
      case BuiltInSound.womb:
        return Icons.favorite_border_rounded;
      case BuiltInSound.ocean:
        return Icons.waves_rounded;
      case BuiltInSound.rain:
        return Icons.water_drop_outlined;
      case BuiltInSound.rainThunder:
        return Icons.thunderstorm_outlined;
      case BuiltInSound.wind:
        return Icons.air_rounded;
      case BuiltInSound.brook:
        return Icons.water_outlined;
      case BuiltInSound.campfire:
        return Icons.local_fire_department_outlined;
      case BuiltInSound.fan:
        return Icons.mode_fan_off_outlined;
      case BuiltInSound.hairDryer:
        return Icons.air_outlined;
      case BuiltInSound.carRide:
        return Icons.directions_car_outlined;
      case BuiltInSound.trainRide:
        return Icons.train_outlined;
      case BuiltInSound.washingMachine:
        return Icons.local_laundry_service_outlined;
    }
  }

  Future<void> _importSound() async {
    if (_isImporting) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const [
          'mp3',
          'm4a',
          'aac',
          'wav',
          'aif',
          'aiff',
          'caf',
          'flac',
          'ogg',
        ],
      );
      final path = file?.path;
      if (file == null || path == null || !mounted) return;
      final defaultName = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
      final chosenName = await _promptSoundName(
        title: 'Name Your Sound',
        initialValue: defaultName.isEmpty ? 'My Sound' : defaultName,
        confirmLabel: 'Import',
      );
      if (chosenName == null || !mounted) return;

      setState(() => _isImporting = true);
      final ok = await widget.controller.importCustomSound(
        sourcePath: path,
        displayName: chosenName.trim().isEmpty ? 'My Sound' : chosenName.trim(),
        selectAndPlay: true,
      );
      if (mounted) {
        setState(() => _isImporting = false);
      }
      if (!ok) {
        messenger?.showSnackBar(
          const SnackBar(
            content: Text('Could not read that audio file (needs at least 1 second).'),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _isImporting = false);
      messenger?.showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
    }
  }

  Future<String?> _promptSoundName({
    required String title,
    required String initialValue,
    String confirmLabel = 'Save',
  }) async {
    final textController = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ShushBabyColors.sheetSurface,
        title: Text(
          title,
          style: const TextStyle(color: ShushBabyColors.textPrimary, fontSize: 16),
        ),
        content: TextField(
          controller: textController,
          autofocus: true,
          style: const TextStyle(color: ShushBabyColors.textPrimary),
          cursorColor: ShushBabyColors.primaryRed,
          decoration: const InputDecoration(
            hintText: 'Sound name',
            hintStyle: TextStyle(color: ShushBabyColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: ShushBabyColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(textController.text),
            child: Text(
              confirmLabel,
              style: const TextStyle(color: ShushBabyColors.primaryRed),
            ),
          ),
        ],
      ),
    );
    textController.dispose();
    return result;
  }

  Future<void> _showImportedOptions(ShushRecordingSlot slot) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ShushBabyColors.sheetSurface,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (sheetContext) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final current = widget.controller.findShushSlot(slot.slotId) ?? slot;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                  const SizedBox(height: 14),
                  Text(
                    current.label,
                    style: const TextStyle(
                      color: ShushBabyColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Blend with faint Brown Noise',
                      style: TextStyle(
                        color: ShushBabyColors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: const Text(
                      'Adds a gentle womb rumble underneath this sound',
                      style: TextStyle(
                        color: ShushBabyColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    value: current.blendWithBrownNoise,
                    onChanged: (v) => widget.controller
                        .toggleShushBrownBlend(current.slotId, v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.edit_outlined,
                      color: ShushBabyColors.textSecondary,
                    ),
                    title: const Text(
                      'Rename Sound',
                      style: TextStyle(color: ShushBabyColors.textPrimary),
                    ),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final renamed = await _promptSoundName(
                        title: 'Rename Sound',
                        initialValue: current.label,
                      );
                      if (renamed != null && renamed.trim().isNotEmpty) {
                        await widget.controller
                            .renameCustomSound(current.slotId, renamed);
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.delete_outline_rounded,
                      color: ShushBabyColors.primaryRed,
                    ),
                    title: const Text(
                      'Delete Sound',
                      style: TextStyle(color: ShushBabyColors.primaryRed),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      widget.controller.deleteImportedSound(current.slotId);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<SoundCategory> _visibleCategories() {
    switch (_filter) {
      case _SoundFilter.all:
        return SoundCategory.values;
      case _SoundFilter.custom:
        return const [];
      case _SoundFilter.noise:
        return const [SoundCategory.noise];
      case _SoundFilter.womb:
        return const [SoundCategory.wombAndShush];
      case _SoundFilter.nature:
        return const [SoundCategory.nature];
      case _SoundFilter.home:
        return const [SoundCategory.homeAndTravel];
    }
  }

  bool get _showCustomSections =>
      _filter == _SoundFilter.all || _filter == _SoundFilter.custom;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final categories = _visibleCategories();

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Column(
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
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Sleep Sound',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: ShushBabyColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onOpenShushRecorder();
                            },
                            icon: const Icon(
                              Icons.mic_none_rounded,
                              size: 18,
                              color: ShushBabyColors.primaryRed,
                            ),
                            label: const Text(
                              'Record Shush',
                              style: TextStyle(
                                color: ShushBabyColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _SoundFilter.values.map((f) {
                            final selected = _filter == f;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () => setState(() => _filter = f),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? ShushBabyColors.primaryRed.withValues(alpha: 0.28)
                                        : ShushBabyColors.cardSurface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: selected
                                          ? ShushBabyColors.primaryRed
                                          : ShushBabyColors.cardBorder,
                                    ),
                                  ),
                                  child: Text(
                                    f.label,
                                    style: TextStyle(
                                      color: selected
                                          ? ShushBabyColors.textPrimary
                                          : ShushBabyColors.textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_showCustomSections) ...[
                          const _SectionHeader('ADD CUSTOM SOUND'),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _CustomActionCard(
                                  icon: Icons.audio_file_outlined,
                                  label: _isImporting ? 'Importing...' : 'Import File',
                                  subtitle: 'MP3, M4A, WAV',
                                  onTap: _importSound,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _CustomActionCard(
                                  icon: Icons.mic_none_rounded,
                                  label: 'Record',
                                  subtitle: 'Shush or hum',
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    widget.onOpenShushRecorder();
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _CustomActionCard(
                                  icon: Icons.tune_rounded,
                                  label: 'Mix 2 Sounds',
                                  subtitle: 'Custom blend',
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    widget.onOpenCustomMix(null);
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (ctrl.customMixes.isNotEmpty) ...[
                            const _SectionHeader('MY CUSTOM MIXES'),
                            const SizedBox(height: 8),
                            ...ctrl.customMixes.map((mix) {
                              final selection = SoundSelection.customMix(mix.id);
                              return _SoundTile(
                                icon: Icons.tune_rounded,
                                title: mix.label,
                                subtitle: mix.subtitle,
                                selected: ctrl.selectedSound == selection,
                                onTap: () => ctrl.selectSound(selection),
                                trailingAction: IconButton(
                                  tooltip: 'Edit mix',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onOpenCustomMix(mix);
                                  },
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 19,
                                    color: ShushBabyColors.textSecondary,
                                  ),
                                ),
                              );
                            }),
                            const SizedBox(height: 8),
                          ],
                          if (ctrl.importedSounds.isNotEmpty) ...[
                            const _SectionHeader('MY IMPORTED SOUNDS'),
                            const SizedBox(height: 8),
                            ...ctrl.importedSounds.map((slot) {
                              final selection =
                                  SoundSelection.customShush(slot.slotId);
                              return _SoundTile(
                                icon: Icons.audio_file_outlined,
                                title: slot.label,
                                subtitle:
                                    '${_formatDuration(slot.durationSeconds)} seamless loop${slot.blendWithBrownNoise ? ' + brown noise' : ''}',
                                selected: ctrl.selectedSound == selection,
                                onTap: () => ctrl.selectSound(selection),
                                trailingAction: IconButton(
                                  tooltip: 'Sound options',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _showImportedOptions(slot),
                                  icon: const Icon(
                                    Icons.more_horiz_rounded,
                                    size: 20,
                                    color: ShushBabyColors.textSecondary,
                                  ),
                                ),
                              );
                            }),
                            const SizedBox(height: 8),
                          ],
                          if (_filter == _SoundFilter.custom) ...[
                            const _SectionHeader('MY RECORDED SHUSH (ON-DEVICE)'),
                            const SizedBox(height: 8),
                            ...ctrl.shushSlots.map((slot) => _buildShushSlotTile(slot)),
                            const SizedBox(height: 8),
                          ],
                        ],
                        for (final category in categories) ...[
                          _SectionHeader(category.label.toUpperCase()),
                          const SizedBox(height: 8),
                          ...BuiltInSound.byCategory(category).map((sound) {
                            final selection = SoundSelection.builtIn(sound);
                            final isSelected = ctrl.selectedSound == selection;
                            return _SoundTile(
                              icon: _iconForSound(sound),
                              title: sound.label,
                              subtitle: sound.subtitle,
                              selected: isSelected,
                              onTap: () => ctrl.selectSound(selection),
                            );
                          }),
                          const SizedBox(height: 8),
                        ],
                        if (_filter == _SoundFilter.all) ...[
                          const _SectionHeader('MY RECORDED SHUSH (ON-DEVICE)'),
                          const SizedBox(height: 8),
                          ...ctrl.shushSlots.map((slot) => _buildShushSlotTile(slot)),
                          const SizedBox(height: 8),
                        ],
                        const SizedBox(height: 6),
                        const _SectionHeader('SLEEP FADE TIMER (5-MIN GRADUAL FADE)'),
                        const SizedBox(height: 10),
                        Row(
                          children: SleepTimerPreset.values.map((preset) {
                            final selected = ctrl.sleepTimer == preset;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: GestureDetector(
                                  onTap: () => ctrl.setSleepTimer(preset),
                                  child: Container(
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? ShushBabyColors.primaryRed.withValues(alpha: 0.28)
                                          : ShushBabyColors.cardSurface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: selected
                                            ? ShushBabyColors.primaryRed
                                            : ShushBabyColors.cardBorder,
                                      ),
                                    ),
                                    child: Text(
                                      preset.label,
                                      style: TextStyle(
                                        color: selected
                                            ? ShushBabyColors.textPrimary
                                            : ShushBabyColors.textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onOpenSaveToMode();
                            },
                            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                            label: const Text('Save these settings to a Night Mode'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShushSlotTile(ShushRecordingSlot slot) {
    final selection = SoundSelection.customShush(slot.slotId);
    final isSelected = widget.controller.selectedSound == selection;
    return _SoundTile(
      icon: slot.hasRecording ? Icons.mic_rounded : Icons.mic_none_rounded,
      title: slot.label,
      subtitle: slot.hasRecording
          ? '${slot.durationSeconds.toStringAsFixed(1)}s seamless loop${slot.blendWithBrownNoise ? ' + brown noise' : ''}'
          : 'Empty — tap to record',
      selected: isSelected,
      enabled: slot.hasRecording,
      onTap: slot.hasRecording
          ? () => widget.controller.selectSound(selection)
          : () {
              Navigator.of(context).pop();
              widget.onOpenShushRecorder();
            },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: ShushBabyColors.textMuted,
        fontSize: 11,
        letterSpacing: 1.4,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _CustomActionCard extends StatelessWidget {
  const _CustomActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: ShushBabyColors.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: ShushBabyColors.primaryRed.withValues(alpha: 0.65),
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: ShushBabyColors.primaryRed),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ShushBabyColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ShushBabyColors.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoundTile extends StatelessWidget {
  const _SoundTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.trailingAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? ShushBabyColors.primaryRed.withValues(alpha: 0.22)
                : ShushBabyColors.cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? ShushBabyColors.primaryRed
                  : ShushBabyColors.cardBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.graphic_eq_rounded : icon,
                size: 20,
                color: selected
                    ? ShushBabyColors.primaryRed
                    : ShushBabyColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: enabled
                            ? ShushBabyColors.textPrimary
                            : ShushBabyColors.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: ShushBabyColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: ShushBabyColors.primaryRed,
                ),
              ?trailingAction,
            ],
          ),
        ),
      ),
    );
  }
}
