import 'package:material_ui/material_ui.dart';

import '../../models/bluetooth_audio_device.dart';
import '../../state/hushglow_controller.dart';
import '../../theme/hushglow_theme.dart';

/// Zero-glare dim bottom sheet for connecting and routing sleep audio to a Bluetooth device.
class BluetoothAudioSheet extends StatefulWidget {
  const BluetoothAudioSheet({
    super.key,
    required this.controller,
  });

  final HushGlowController controller;

  @override
  State<BluetoothAudioSheet> createState() => _BluetoothAudioSheetState();
}

class _BluetoothAudioSheetState extends State<BluetoothAudioSheet> {
  @override
  void initState() {
    super.initState();
    widget.controller.refreshAudioRoute(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final route = ctrl.audioRoute;
        final active = route.activeDevice;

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
                Row(
                  children: [
                    const Text(
                      'Bluetooth & Audio',
                      style: TextStyle(
                        color: HushGlowColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Refresh audio devices',
                      onPressed: ctrl.isRefreshingBluetooth
                          ? null
                          : () => ctrl.refreshAudioRoute(),
                      icon: Icon(
                        Icons.refresh_rounded,
                        color: ctrl.isRefreshingBluetooth
                            ? HushGlowColors.textMuted
                            : HushGlowColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Active audio route summary card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: active.isBluetooth
                        ? HushGlowColors.primaryRed.withValues(alpha: 0.16)
                        : HushGlowColors.cardSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: active.isBluetooth
                          ? HushGlowColors.primaryRed
                          : HushGlowColors.cardBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: HushGlowColors.primaryRed.withValues(
                            alpha: active.isBluetooth ? 0.28 : 0.12,
                          ),
                        ),
                        child: Icon(
                          _iconForDevice(active),
                          color: active.isBluetooth
                              ? HushGlowColors.primaryRed
                              : HushGlowColors.textPrimary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              active.name,
                              style: const TextStyle(
                                color: HushGlowColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _activeStatusSubtitle(route),
                              style: const TextStyle(
                                color: HushGlowColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (route.permissionRequired) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: HushGlowColors.cardSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: HushGlowColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Allow Bluetooth access to list paired nursery speakers directly here.',
                          style: TextStyle(
                            color: HushGlowColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: HushGlowColors.textPrimary,
                              side: const BorderSide(
                                color: HushGlowColors.primaryRed,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: ctrl.requestBluetoothPermission,
                            icon: const Icon(
                              Icons.bluetooth_rounded,
                              size: 18,
                              color: HushGlowColors.primaryRed,
                            ),
                            label: const Text('Allow Bluetooth Access'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                const Text(
                  'AUDIO OUTPUT DEVICES',
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),

                ...route.availableDevices.map((device) {
                  return _DeviceTile(
                    device: device,
                    icon: _iconForDevice(device),
                    subtitle: _deviceSubtitle(device),
                    onTap: () => ctrl.selectAudioDevice(device),
                  );
                }),

                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    key: const Key('connect_bluetooth_picker_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: HushGlowColors.primaryRed.withValues(
                        alpha: 0.24,
                      ),
                      foregroundColor: HushGlowColors.textPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: HushGlowColors.primaryRed),
                      ),
                    ),
                    onPressed: ctrl.openAudioOutputPicker,
                    icon: const Icon(Icons.bluetooth_searching_rounded, size: 20),
                    label: const Text(
                      'Connect Bluetooth Device',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('open_bluetooth_settings_button'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HushGlowColors.textSecondary,
                      side: const BorderSide(color: HushGlowColors.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: ctrl.openBluetoothSettings,
                    icon: const Icon(Icons.settings_bluetooth_rounded, size: 18),
                    label: const Text('Bluetooth Settings'),
                  ),
                ),

                if (ctrl.bluetoothStatusMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    ctrl.bluetoothStatusMessage!,
                    style: const TextStyle(
                      color: HushGlowColors.textPrimary,
                      fontSize: 12,
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                const Text(
                  'Tip: Place your Bluetooth speaker across the room from the crib and run a quick Crib dB Check to verify a safe sleep volume.',
                  style: TextStyle(
                    color: HushGlowColors.textMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  IconData _iconForDevice(BluetoothAudioDevice device) {
    switch (device.kind) {
      case AudioOutputKind.bluetooth:
        return device.isConnected
            ? Icons.bluetooth_connected_rounded
            : Icons.bluetooth_rounded;
      case AudioOutputKind.wiredHeadset:
        return Icons.headphones_rounded;
      case AudioOutputKind.airPlayOrCast:
        return Icons.cast_connected_rounded;
      case AudioOutputKind.phoneSpeaker:
        return Icons.speaker_phone_rounded;
      case AudioOutputKind.other:
        return Icons.volume_up_rounded;
    }
  }

  String _activeStatusSubtitle(AudioRouteState route) {
    if (route.isBluetoothConnected) {
      return 'Connected via Bluetooth • Sleep sounds play here';
    }
    if (!route.bluetoothEnabled) {
      return 'Bluetooth is off • Turn on Bluetooth to connect a speaker';
    }
    return 'Playing on ${route.activeDevice.name} • Tap below to connect Bluetooth';
  }

  String _deviceSubtitle(BluetoothAudioDevice device) {
    if (device.isActiveRoute) {
      return device.isBluetooth ? 'Active • Bluetooth' : 'Active output';
    }
    if (device.isBluetooth) {
      return device.isConnected
          ? 'Connected • Tap to route audio here'
          : 'Paired • Tap to connect in Bluetooth Settings';
    }
    if (device.kind == AudioOutputKind.phoneSpeaker) {
      return 'Built-in phone speaker';
    }
    return device.isConnected ? 'Connected • Tap to switch' : 'Available';
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.icon,
    required this.subtitle,
    required this.onTap,
  });

  final BluetoothAudioDevice device;
  final IconData icon;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = device.isActiveRoute;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        label: '${device.name}, $subtitle',
        selected: active,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: active
                  ? HushGlowColors.primaryRed.withValues(alpha: 0.22)
                  : HushGlowColors.cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active
                    ? HushGlowColors.primaryRed
                    : HushGlowColors.cardBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: active
                      ? HushGlowColors.primaryRed
                      : HushGlowColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        style: TextStyle(
                          color: device.isConnected
                              ? HushGlowColors.textPrimary
                              : HushGlowColors.textSecondary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: HushGlowColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (active)
                  const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: HushGlowColors.primaryRed,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: HushGlowColors.textMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
