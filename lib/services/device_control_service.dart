import 'package:flutter/services.dart';

import 'platform_channels.dart';

/// Controls hardware screen brightness, screen wake lock, and subtle haptics.
abstract class DeviceControlService {
  Future<double?> getSystemBrightness();
  Future<void> setScreenBrightness(double brightness);
  Future<void> restoreSystemBrightness();
  Future<void> setWakeLock(bool enabled);
  Future<void> hapticTick();
  Future<void> hapticConfirm();
  Future<String?> getAppDataDirectory();
}

class NativeDeviceControlService implements DeviceControlService {
  NativeDeviceControlService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(ShushBabyChannels.device);

  final MethodChannel _channel;

  @override
  Future<double?> getSystemBrightness() async {
    try {
      return await _channel.invokeMethod<double>('getBrightness');
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> setScreenBrightness(double brightness) async {
    try {
      await _channel.invokeMethod<void>('setBrightness', {
        'brightness': brightness.clamp(0.01, 1.0),
      });
    } on MissingPluginException {
      // Safe no-op in tests.
    }
  }

  @override
  Future<void> restoreSystemBrightness() async {
    try {
      await _channel.invokeMethod<void>('setBrightness', {'brightness': -1.0});
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  @override
  Future<void> setWakeLock(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setWakeLock', {'enabled': enabled});
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  @override
  Future<void> hapticTick() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  @override
  Future<void> hapticConfirm() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  @override
  Future<String?> getAppDataDirectory() async {
    try {
      return await _channel.invokeMethod<String>('getAppDataDir');
    } on MissingPluginException {
      return null;
    }
  }
}
