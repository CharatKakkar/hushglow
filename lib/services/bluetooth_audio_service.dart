import 'dart:async';

import 'package:flutter/services.dart';

import '../models/bluetooth_audio_device.dart';
import 'platform_channels.dart';

/// Cross-platform service for discovering, routing to, and monitoring Bluetooth audio devices.
abstract class BluetoothAudioService {
  /// Stream of route state updates pushed from native iOS/Android observers.
  Stream<AudioRouteState> get routeStateStream;

  /// Queries the current active output route and connected/paired Bluetooth audio devices.
  Future<AudioRouteState> getRouteState();

  /// Requests runtime Bluetooth permission if required by the OS (Android 12+ BLUETOOTH_CONNECT).
  Future<bool> requestBluetoothPermission();

  /// Routes HushGlow audio to a specific output device ID (or phone speaker).
  /// Returns true if the OS accepted the route request.
  Future<bool> selectDevice(String deviceId);

  /// Opens the platform-native audio output picker (iOS AVRoutePickerView / Android Output Switcher).
  Future<bool> openOutputPicker();

  /// Opens system Bluetooth settings so the user can pair or manage Bluetooth speakers.
  Future<bool> openBluetoothSettings();

  void dispose();
}

/// Native iOS (`AVAudioSession` + `AVRoutePickerView`) and Android
/// (`AudioManager` + `BluetoothAdapter` + `AudioTrack.setPreferredDevice`) bridge.
class NativeBluetoothAudioService implements BluetoothAudioService {
  NativeBluetoothAudioService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(HushGlowChannels.bluetooth) {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  final MethodChannel _channel;
  final StreamController<AudioRouteState> _controller =
      StreamController<AudioRouteState>.broadcast();

  @override
  Stream<AudioRouteState> get routeStateStream => _controller.stream;

  Future<void> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onRouteChanged' &&
        call.arguments is Map<Object?, Object?>) {
      final state =
          AudioRouteState.fromMap(call.arguments as Map<Object?, Object?>);
      if (!_controller.isClosed) {
        _controller.add(state);
      }
    }
  }

  @override
  Future<AudioRouteState> getRouteState() async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'getRouteState',
      );
      if (raw == null) return AudioRouteState.initial;
      return AudioRouteState.fromMap(raw);
    } on MissingPluginException {
      return AudioRouteState.initial;
    } on PlatformException {
      return AudioRouteState.initial;
    }
  }

  @override
  Future<bool> requestBluetoothPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestBluetoothPermission',
      );
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> selectDevice(String deviceId) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'selectDevice',
        {'deviceId': deviceId},
      );
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openOutputPicker() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openOutputPicker');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openBluetoothSettings() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openBluetoothSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    _controller.close();
  }
}
