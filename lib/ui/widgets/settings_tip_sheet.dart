import 'package:material_ui/material_ui.dart';

import '../../models/tip_tier.dart';
import '../../state/hushglow_controller.dart';
import '../../theme/hushglow_theme.dart';

/// Dim settings drawer housing Safe Volume Cap, display preferences,
/// offline privacy promise, and the optional non-intrusive Tip Jar.
class SettingsTipSheet extends StatefulWidget {
  const SettingsTipSheet({
    super.key,
    required this.controller,
    this.onOpenBluetooth,
  });

  final HushGlowController controller;
  final VoidCallback? onOpenBluetooth;

  @override
  State<SettingsTipSheet> createState() => _SettingsTipSheetState();
}

class _SettingsTipSheetState extends State<SettingsTipSheet> {
  String? _tipStatus;
  bool _purchasing = false;

  @override
  void initState() {
    super.initState();
    widget.controller.loadTipPrices();
  }

  Future<void> _handleTip(TipTier tier) async {
    setState(() {
      _purchasing = true;
      _tipStatus = null;
    });
    final res = await widget.controller.purchaseTip(tier);
    if (!mounted) return;
    setState(() {
      _purchasing = false;
      _tipStatus = res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
                  'Settings',
                  style: TextStyle(
                    color: HushGlowColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                if (widget.onOpenBluetooth != null) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onOpenBluetooth!();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: widget.controller.isBluetoothConnected
                            ? HushGlowColors.primaryRed.withValues(alpha: 0.16)
                            : HushGlowColors.cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: widget.controller.isBluetoothConnected
                              ? HushGlowColors.primaryRed
                              : HushGlowColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            widget.controller.isBluetoothConnected
                                ? Icons.bluetooth_connected_rounded
                                : Icons.bluetooth_rounded,
                            size: 20,
                            color: widget.controller.isBluetoothConnected
                                ? HushGlowColors.primaryRed
                                : HushGlowColors.textPrimary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Bluetooth Audio Device',
                                  style: TextStyle(
                                    color: HushGlowColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.controller.isBluetoothConnected
                                      ? 'Connected: ${widget.controller.activeAudioDevice.name}'
                                      : 'Output: ${widget.controller.activeAudioDevice.name} • Tap to connect',
                                  style: const TextStyle(
                                    color: HushGlowColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: HushGlowColors.textMuted,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Safe Volume Cap',
                    style: TextStyle(color: HushGlowColors.textPrimary, fontSize: 15),
                  ),
                  subtitle: Text(
                    'Limits max volume to ${(widget.controller.safeVolumeCap * 100).round()}% based on Crib Check',
                    style: const TextStyle(
                      color: HushGlowColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  value: widget.controller.safeVolumeCapEnabled,
                  onChanged: widget.controller.setSafeVolumeCapEnabled,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Keep screen awake while glowing',
                    style: TextStyle(color: HushGlowColors.textPrimary, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Automatically releases wake lock during Blackout',
                    style: TextStyle(
                      color: HushGlowColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  value: widget.controller.keepScreenAwake,
                  onChanged: widget.controller.setKeepScreenAwake,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Restore brightness on exit',
                    style: TextStyle(color: HushGlowColors.textPrimary, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Returns system brightness when switching apps',
                    style: TextStyle(
                      color: HushGlowColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  value: widget.controller.restoreBrightnessOnExit,
                  onChanged: widget.controller.setRestoreBrightnessOnExit,
                ),
                const Divider(color: HushGlowColors.cardBorder, height: 28),
                const Text(
                  'SUPPORT HUSHGLOW (OPTIONAL TIP JAR)',
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'HushGlow is 100% free with zero ads, zero subscriptions, and zero tracking. Tips are completely optional.',
                  style: TextStyle(
                    color: HushGlowColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                ...TipTier.defaults.map((tier) {
                  final price =
                      widget.controller.tipPrices[tier.productId] ?? tier.fallbackPrice;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _purchasing ? null : () => _handleTip(tier),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: HushGlowColors.cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: HushGlowColors.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tier.title,
                                    style: const TextStyle(
                                      color: HushGlowColors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    tier.subtitle,
                                    style: const TextStyle(
                                      color: HushGlowColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              price,
                              style: const TextStyle(
                                color: HushGlowColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                if (_tipStatus != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _tipStatus!,
                    style: const TextStyle(
                      color: HushGlowColors.textPrimary,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Privacy Pledge: Works 100% offline in Airplane Mode. No accounts, no analytics, and no audio ever leaves your phone.',
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
