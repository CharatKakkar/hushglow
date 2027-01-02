import 'package:material_ui/material_ui.dart';

import '../../models/custom_sound_mix.dart';
import '../../models/sound_profile.dart';
import '../../state/shushbaby_controller.dart';
import '../../theme/shushbaby_theme.dart';

/// Zero-glare bottom sheet for creating or editing a custom 2-sound mix.
class CustomMixSheet extends StatefulWidget {
  const CustomMixSheet({
    super.key,
    required this.controller,
    this.existingMix,
  });

  final ShushBabyController controller;
  final CustomSoundMix? existingMix;

  @override
  State<CustomMixSheet> createState() => _CustomMixSheetState();
}

class _CustomMixSheetState extends State<CustomMixSheet> {
  late BuiltInSound _primary;
  late BuiltInSound _secondary;
  late double _balance;
  late final TextEditingController _nameController;
  bool _previewed = false;
  bool _saved = false;
  late final bool _wasPlayingBeforeOpen;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMix;
    _primary = existing?.primarySound ?? BuiltInSound.brownNoise;
    _secondary = existing?.secondarySound ?? BuiltInSound.rain;
    _balance = existing?.balance ?? 0.5;
    _nameController = TextEditingController(text: existing?.label ?? '');
    _wasPlayingBeforeOpen = widget.controller.isPlaying;
  }

  @override
  void dispose() {
    _nameController.dispose();
    if (_previewed && !_saved) {
      if (_wasPlayingBeforeOpen) {
        widget.controller.startAudio(fadeMs: 400);
      } else {
        widget.controller.stopAudio(fadeMs: 400);
      }
    }
    super.dispose();
  }

  String get _defaultName => '${_primary.label} + ${_secondary.label}';

  Future<void> _preview() async {
    _previewed = true;
    await widget.controller.previewCustomMix(
      primarySound: _primary,
      secondarySound: _secondary,
      balance: _balance,
      label: _nameController.text.trim().isEmpty
          ? _defaultName
          : _nameController.text.trim(),
    );
  }

  Future<void> _save() async {
    _saved = true;
    await widget.controller.saveCustomMix(
      existingId: widget.existingMix?.id,
      label: _nameController.text.trim().isEmpty
          ? _defaultName
          : _nameController.text.trim(),
      primarySound: _primary,
      secondarySound: _secondary,
      balance: _balance,
      selectAndPlay: true,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = widget.existingMix;
    if (existing == null) return;
    _saved = true;
    await widget.controller.deleteCustomMix(existing.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final primaryPct = ((1.0 - _balance) * 100).round();
    final secondaryPct = (_balance * 100).round();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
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
                      Text(
                        widget.existingMix == null
                            ? 'Create Sound Mix'
                            : 'Edit Sound Mix',
                        style: const TextStyle(
                          color: ShushBabyColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Blend any two built-in sounds in real time to create your own soothing backdrop.',
                        style: TextStyle(
                          color: ShushBabyColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'MIX NAME (OPTIONAL)',
                        style: TextStyle(
                          color: ShushBabyColors.textMuted,
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameController,
                        style: const TextStyle(
                          color: ShushBabyColors.textPrimary,
                          fontSize: 14,
                        ),
                        cursorColor: ShushBabyColors.primaryRed,
                        decoration: InputDecoration(
                          hintText: _defaultName,
                          hintStyle:
                              const TextStyle(color: ShushBabyColors.textMuted),
                          filled: true,
                          fillColor: ShushBabyColors.cardSurface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: ShushBabyColors.cardBorder,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: ShushBabyColors.primaryRed,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'FIRST SOUND',
                        style: TextStyle(
                          color: ShushBabyColors.textMuted,
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _SoundChoiceStrip(
                        selected: _primary,
                        onSelected: (s) {
                          setState(() => _primary = s);
                          if (_previewed) _preview();
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'SECOND SOUND',
                        style: TextStyle(
                          color: ShushBabyColors.textMuted,
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _SoundChoiceStrip(
                        selected: _secondary,
                        onSelected: (s) {
                          setState(() => _secondary = s);
                          if (_previewed) _preview();
                        },
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_primary.label} $primaryPct%',
                              style: const TextStyle(
                                color: ShushBabyColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${_secondary.label} $secondaryPct%',
                            style: const TextStyle(
                              color: ShushBabyColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: ShushBabyColors.primaryRed,
                          inactiveTrackColor: ShushBabyColors.cardBorder,
                          thumbColor: ShushBabyColors.primaryRed,
                          overlayColor:
                              ShushBabyColors.primaryRed.withValues(alpha: 0.2),
                        ),
                        child: Slider(
                          value: _balance,
                          min: 0.1,
                          max: 0.9,
                          divisions: 16,
                          onChanged: (v) {
                            setState(() => _balance = v);
                          },
                          onChangeEnd: (_) {
                            if (_previewed) _preview();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ShushBabyColors.textPrimary,
                            side: const BorderSide(
                              color: ShushBabyColors.cardBorder,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                          onPressed: _preview,
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Preview'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ShushBabyColors.primaryRed
                                  .withValues(alpha: 0.35),
                              foregroundColor: ShushBabyColors.textPrimary,
                              side: const BorderSide(
                                color: ShushBabyColors.primaryRed,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _save,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Save & Play Mix'),
                          ),
                        ),
                      ],
                    ),
                    if (widget.existingMix != null) ...[
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton.icon(
                          onPressed: _delete,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: ShushBabyColors.textSecondary,
                          ),
                          label: const Text(
                            'Delete Mix',
                            style: TextStyle(color: ShushBabyColors.textSecondary),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoundChoiceStrip extends StatelessWidget {
  const _SoundChoiceStrip({
    required this.selected,
    required this.onSelected,
  });

  final BuiltInSound selected;
  final ValueChanged<BuiltInSound> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: BuiltInSound.values.map((sound) {
          final isSelected = sound == selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onSelected(sound),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? ShushBabyColors.primaryRed.withValues(alpha: 0.28)
                      : ShushBabyColors.cardSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected
                        ? ShushBabyColors.primaryRed
                        : ShushBabyColors.cardBorder,
                  ),
                ),
                child: Text(
                  sound.label,
                  style: TextStyle(
                    color: isSelected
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
    );
  }
}
