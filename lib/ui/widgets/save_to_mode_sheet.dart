import 'package:material_ui/material_ui.dart';

import '../../models/night_mode.dart';
import '../../state/shushbaby_controller.dart';
import '../../theme/shushbaby_theme.dart';

/// Explicit "Save to mode" sheet: pick Feed / Diaper / Sleep, review what will
/// be saved, choose per-mode behaviours, then confirm. An Undo is offered after.
class SaveToModeSheet extends StatefulWidget {
  const SaveToModeSheet({
    super.key,
    required this.controller,
    this.initialMode,
  });

  final ShushBabyController controller;
  final NightModeType? initialMode;

  @override
  State<SaveToModeSheet> createState() => _SaveToModeSheetState();
}

class _SaveToModeSheetState extends State<SaveToModeSheet> {
  late NightModeType _mode;
  late bool _autoDim;
  late bool _fadeToBlack;
  late bool _haptics;

  @override
  void initState() {
    super.initState();
    _select(widget.initialMode ?? widget.controller.activeMode ?? NightModeType.sleep);
  }

  void _select(NightModeType mode) {
    _mode = mode;
    final config = widget.controller.nightModes[mode]!;
    _autoDim = config.autoDim;
    _fadeToBlack = config.fadeToBlack;
    _haptics = config.hapticsEnabled;
  }

  Future<void> _save() async {
    final controller = widget.controller;
    final mode = _mode;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    await controller.saveCurrentAsNightModeDefault(
      mode,
      autoDim: _autoDim,
      fadeToBlack: _fadeToBlack,
      hapticsEnabled: _haptics,
    );
    navigator.pop();
    messenger?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text('Saved to ${mode.label} mode'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => controller.undoNightModeSave(mode),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Save to Night Mode',
              style: TextStyle(
                color: ShushBabyColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Saves what you have now: ${c.lightPreset.label} at '
              '${(c.brightness * 100).round()}% • ${c.activeSoundLabel} • '
              '${(c.volume * 100).round()}% volume • ${c.sleepTimer.label}',
              style: const TextStyle(
                color: ShushBabyColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: NightModeType.values.map((mode) {
                final selected = mode == _mode;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: () => setState(() => _select(mode)),
                      child: Container(
                        height: 48,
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
                          mode.label,
                          style: TextStyle(
                            color: selected
                                ? ShushBabyColors.textPrimary
                                : ShushBabyColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dim after 5 minutes'),
              value: _autoDim,
              onChanged: (v) => setState(() => _autoDim = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fade screen to black over 30 seconds'),
              value: _fadeToBlack,
              onChanged: (v) => setState(() => _fadeToBlack = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Vibration feedback'),
              value: _haptics,
              onChanged: (v) => setState(() => _haptics = v),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: _save,
                child: Text('Save to ${_mode.label}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
