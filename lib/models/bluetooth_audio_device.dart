/// Classification of an audio output route supported by HushGlow.
enum AudioOutputKind {
  phoneSpeaker('phone_speaker', 'Phone Speaker'),
  bluetooth('bluetooth', 'Bluetooth'),
  wiredHeadset('wired_headset', 'Wired Audio'),
  airPlayOrCast('airplay_or_cast', 'Wireless Audio'),
  other('other', 'Audio Output');

  const AudioOutputKind(this.id, this.defaultLabel);

  final String id;
  final String defaultLabel;

  static AudioOutputKind fromId(String? id) {
    for (final kind in values) {
      if (kind.id == id) return kind;
    }
    return AudioOutputKind.other;
  }
}

/// Represents an audio output device (Bluetooth speaker/headphones, phone speaker, etc.).
class BluetoothAudioDevice {
  const BluetoothAudioDevice({
    required this.id,
    required this.name,
    required this.kind,
    this.isConnected = false,
    this.isActiveRoute = false,
    this.isPaired = false,
  });

  static const BluetoothAudioDevice phoneSpeaker = BluetoothAudioDevice(
    id: 'phone_speaker',
    name: 'Phone Speaker',
    kind: AudioOutputKind.phoneSpeaker,
    isConnected: true,
    isActiveRoute: true,
    isPaired: false,
  );

  final String id;
  final String name;
  final AudioOutputKind kind;
  final bool isConnected;
  final bool isActiveRoute;
  final bool isPaired;

  bool get isBluetooth => kind == AudioOutputKind.bluetooth;

  BluetoothAudioDevice copyWith({
    String? id,
    String? name,
    AudioOutputKind? kind,
    bool? isConnected,
    bool? isActiveRoute,
    bool? isPaired,
  }) {
    return BluetoothAudioDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      isConnected: isConnected ?? this.isConnected,
      isActiveRoute: isActiveRoute ?? this.isActiveRoute,
      isPaired: isPaired ?? this.isPaired,
    );
  }

  factory BluetoothAudioDevice.fromMap(Map<Object?, Object?> map) {
    final kind = AudioOutputKind.fromId(map['kind'] as String?);
    final rawName = (map['name'] as String?)?.trim();
    return BluetoothAudioDevice(
      id: (map['id'] as String?) ?? kind.id,
      name: (rawName == null || rawName.isEmpty) ? kind.defaultLabel : rawName,
      kind: kind,
      isConnected: (map['isConnected'] as bool?) ?? false,
      isActiveRoute: (map['isActiveRoute'] as bool?) ?? false,
      isPaired: (map['isPaired'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'kind': kind.id,
        'isConnected': isConnected,
        'isActiveRoute': isActiveRoute,
        'isPaired': isPaired,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BluetoothAudioDevice &&
        other.id == id &&
        other.name == name &&
        other.kind == kind &&
        other.isConnected == isConnected &&
        other.isActiveRoute == isActiveRoute &&
        other.isPaired == isPaired;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, kind, isConnected, isActiveRoute, isPaired);
}

/// Snapshot of the current audio output route and discovered Bluetooth devices.
class AudioRouteState {
  const AudioRouteState({
    required this.activeDevice,
    required this.availableDevices,
    this.bluetoothEnabled = true,
    this.permissionRequired = false,
    this.canOpenNativeRoutePicker = true,
  });

  static const AudioRouteState initial = AudioRouteState(
    activeDevice: BluetoothAudioDevice.phoneSpeaker,
    availableDevices: [BluetoothAudioDevice.phoneSpeaker],
    bluetoothEnabled: true,
    permissionRequired: false,
    canOpenNativeRoutePicker: true,
  );

  final BluetoothAudioDevice activeDevice;
  final List<BluetoothAudioDevice> availableDevices;
  final bool bluetoothEnabled;
  final bool permissionRequired;
  final bool canOpenNativeRoutePicker;

  bool get isBluetoothConnected => activeDevice.isBluetooth;

  List<BluetoothAudioDevice> get bluetoothDevices =>
      availableDevices.where((d) => d.isBluetooth).toList(growable: false);

  factory AudioRouteState.fromMap(Map<Object?, Object?> map) {
    final rawDevices = map['availableDevices'];
    final devices = <BluetoothAudioDevice>[];
    if (rawDevices is List) {
      for (final item in rawDevices) {
        if (item is Map<Object?, Object?>) {
          devices.add(BluetoothAudioDevice.fromMap(item));
        }
      }
    }

    BluetoothAudioDevice active;
    final rawActive = map['activeDevice'];
    if (rawActive is Map<Object?, Object?>) {
      active = BluetoothAudioDevice.fromMap(rawActive);
    } else {
      active = devices.cast<BluetoothAudioDevice?>().firstWhere(
            (d) => d?.isActiveRoute == true,
            orElse: () => null,
          ) ??
          BluetoothAudioDevice.phoneSpeaker;
    }

    if (devices.isEmpty) {
      devices.add(active);
    }

    return AudioRouteState(
      activeDevice: active,
      availableDevices: List.unmodifiable(devices),
      bluetoothEnabled: (map['bluetoothEnabled'] as bool?) ?? true,
      permissionRequired: (map['permissionRequired'] as bool?) ?? false,
      canOpenNativeRoutePicker:
          (map['canOpenNativeRoutePicker'] as bool?) ?? true,
    );
  }
}
