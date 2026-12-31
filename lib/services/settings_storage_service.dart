import 'dart:convert';
import 'dart:io';

import 'device_control_service.dart';

/// 100% local, zero-cloud JSON persistence for ShushBaby preferences,
/// customized Night Modes, safe volume cap, and custom Shush slot metadata.
abstract class SettingsStorageService {
  Future<Map<String, dynamic>> load();
  Future<void> save(Map<String, dynamic> data);
}

class LocalFileSettingsStorage implements SettingsStorageService {
  LocalFileSettingsStorage(this._deviceControl);

  final DeviceControlService _deviceControl;
  static const String _fileName = 'shushbaby_settings_v1.json';

  Future<File?> _resolveFile() async {
    final dirPath = await _deviceControl.getAppDataDirectory();
    if (dirPath == null || dirPath.isEmpty) return null;
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  @override
  Future<Map<String, dynamic>> load() async {
    try {
      final file = await _resolveFile();
      if (file == null || !await file.exists()) return {};
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Corrupt or inaccessible local file degrades safely to defaults.
    }
    return {};
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (_) {
      // Never crash the 3 a.m. nightlight if disk write fails.
    }
  }
}

/// In-memory storage for deterministic unit and widget tests.
class MemorySettingsStorage implements SettingsStorageService {
  Map<String, dynamic> _data = {};

  @override
  Future<Map<String, dynamic>> load() async => Map<String, dynamic>.from(_data);

  @override
  Future<void> save(Map<String, dynamic> data) async {
    _data = Map<String, dynamic>.from(data);
  }
}
