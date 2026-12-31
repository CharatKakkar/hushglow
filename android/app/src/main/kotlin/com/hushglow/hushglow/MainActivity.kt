package com.hushglow.hushglow

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQ_RECORD_AUDIO = 7010
        private const val REQ_BLUETOOTH_CONNECT = 7011
    }

    private lateinit var micRecorder: HushGlowMicRecorder
    private var pendingMicAction: (() -> Unit)? = null
    private var pendingMicDenied: (() -> Unit)? = null
    private var pendingBluetoothResult: ((Boolean) -> Unit)? = null

    private var bluetoothChannel: MethodChannel? = null
    private var audioDeviceCallback: AudioDeviceCallback? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        micRecorder = HushGlowMicRecorder(File(filesDir, "shush_loops"))

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "com.hushglow/audio").setMethodCallHandler { call, result ->
            when (call.method) {
                "startSound", "switchSound" -> {
                    val intent = Intent(this, HushGlowAudioService::class.java).apply {
                        action = HushGlowAudioService.ACTION_START
                        putExtra(HushGlowAudioService.EXTRA_SOUND_ID, call.argument<String>("soundId") ?: "brown_noise")
                        putExtra(HushGlowAudioService.EXTRA_VOLUME, (call.argument<Double>("volume") ?: 0.4).toFloat())
                        putExtra(
                            HushGlowAudioService.EXTRA_FADE_MS,
                            call.argument<Int>("fadeMs") ?: call.argument<Int>("crossfadeMs") ?: 1800
                        )
                        putExtra(HushGlowAudioService.EXTRA_CUSTOM_PATH, call.argument<String>("customFilePath"))
                        putExtra(HushGlowAudioService.EXTRA_BLEND_BROWN, call.argument<Boolean>("blendBrownNoise") ?: false)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }

                "stopSound" -> {
                    val intent = Intent(this, HushGlowAudioService::class.java).apply {
                        action = HushGlowAudioService.ACTION_STOP
                        putExtra(HushGlowAudioService.EXTRA_FADE_MS, call.argument<Int>("fadeMs") ?: 1800)
                    }
                    startService(intent)
                    result.success(null)
                }

                "setVolume" -> {
                    val intent = Intent(this, HushGlowAudioService::class.java).apply {
                        action = HushGlowAudioService.ACTION_SET_VOLUME
                        putExtra(HushGlowAudioService.EXTRA_VOLUME, (call.argument<Double>("volume") ?: 0.4).toFloat())
                        putExtra(HushGlowAudioService.EXTRA_FADE_MS, call.argument<Int>("fadeMs") ?: 120)
                    }
                    startService(intent)
                    result.success(null)
                }

                "startShushRecording" -> {
                    withMicPermission(
                        onGranted = { result.success(micRecorder.startShushRecording()) },
                        onDenied = { result.success(false) }
                    )
                }

                "stopShushRecording" -> {
                    val slotId = call.argument<String>("slotId") ?: "custom_shush_0"
                    Thread {
                        val info = micRecorder.stopShushRecording(slotId)
                        runOnUiThread { result.success(info) }
                    }.start()
                }

                "deleteShushRecording" -> {
                    val path = call.argument<String>("filePath")
                    if (!path.isNullOrEmpty()) {
                        try { File(path).delete() } catch (_: Exception) {}
                    }
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "com.hushglow/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "getBrightness" -> {
                    val current = window.attributes.screenBrightness
                    result.success(if (current < 0f) 0.5 else current.toDouble())
                }
                "setBrightness" -> {
                    val b = (call.argument<Double>("brightness") ?: -1.0).toFloat()
                    val lp = window.attributes
                    lp.screenBrightness = if (b < 0f) WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE else b.coerceIn(0.01f, 1.0f)
                    window.attributes = lp
                    result.success(null)
                }
                "setWakeLock" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                "getAppDataDir" -> result.success(filesDir.absolutePath)
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "com.hushglow/decibel").setMethodCallHandler { call, result ->
            if (call.method != "sampleDecibels") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val durationMs = call.argument<Int>("durationMs") ?: 3000
            withMicPermission(
                onGranted = {
                    Thread {
                        val payload = micRecorder.sampleDecibels(durationMs)
                        runOnUiThread { result.success(payload) }
                    }.start()
                },
                onDenied = { result.success(mapOf("permissionDenied" to true)) }
            )
        }

        MethodChannel(messenger, "com.hushglow/tip_jar").setMethodCallHandler { call, result ->
            when (call.method) {
                "fetchProducts" -> result.success(emptyMap<String, String>())
                "purchaseTip" -> result.success(
                    mapOf(
                        "status" to "unavailable",
                        "message" to "Connect Google Play Billing product IDs in Play Console to enable live tips."
                    )
                )
                else -> result.notImplemented()
            }
        }

        val btChannel = MethodChannel(messenger, "com.hushglow/bluetooth")
        bluetoothChannel = btChannel
        btChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getRouteState" -> result.success(buildAudioRouteState())
                "requestBluetoothPermission" -> requestBluetoothConnectPermission { granted ->
                    result.success(granted)
                }
                "selectDevice" -> {
                    val deviceId = call.argument<String>("deviceId") ?: "phone_speaker"
                    result.success(selectAudioOutputDevice(deviceId))
                }
                "openOutputPicker" -> result.success(openMediaOutputPickerOrBluetoothSettings())
                "openBluetoothSettings" -> result.success(openSystemBluetoothSettings())
                else -> result.notImplemented()
            }
        }

        registerAudioRouteObserver()
    }

    override fun onDestroy() {
        unregisterAudioRouteObserver()
        super.onDestroy()
    }

    private fun registerAudioRouteObserver() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        unregisterAudioRouteObserver()
        val callback = object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
                notifyAudioRouteChanged()
            }

            override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
                // If the user's preferred device disconnected, revert to auto-routing.
                val prefId = HushGlowAudioService.getPreferredOutputDeviceId()
                if (prefId >= 0 && removedDevices?.any { it.id == prefId } == true) {
                    HushGlowAudioService.setPreferredOutputDevice(this@MainActivity, -1)
                }
                notifyAudioRouteChanged()
            }
        }
        audioDeviceCallback = callback
        audioManager.registerAudioDeviceCallback(callback, Handler(Looper.getMainLooper()))
    }

    private fun unregisterAudioRouteObserver() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val cb = audioDeviceCallback ?: return
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        try {
            audioManager?.unregisterAudioDeviceCallback(cb)
        } catch (_: Exception) {}
        audioDeviceCallback = null
    }

    private fun notifyAudioRouteChanged() {
        runOnUiThread {
            bluetoothChannel?.invokeMethod("onRouteChanged", buildAudioRouteState())
        }
    }

    private fun hasBluetoothConnectPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun requestBluetoothConnectPermission(onResult: (Boolean) -> Unit) {
        if (hasBluetoothConnectPermission()) {
            onResult(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            pendingBluetoothResult = onResult
            requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), REQ_BLUETOOTH_CONNECT)
        } else {
            onResult(true)
        }
    }

    @SuppressLint("MissingPermission")
    private fun buildAudioRouteState(): Map<String, Any> {
        val btManager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val btAdapter = btManager?.adapter
        val bluetoothEnabled = btAdapter?.isEnabled ?: false
        val hasPermission = hasBluetoothConnectPermission()
        val permissionRequired = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !hasPermission

        val devices = mutableListOf<MutableMap<String, Any>>()
        val connectedNames = mutableSetOf<String>()
        var phoneSpeakerEntry: MutableMap<String, Any>? = null
        var firstConnectedBluetooth: MutableMap<String, Any>? = null
        var firstConnectedWired: MutableMap<String, Any>? = null
        val preferredId = HushGlowAudioService.getPreferredOutputDeviceId()
        var preferredEntry: MutableMap<String, Any>? = null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val outputs = audioManager?.getDevices(AudioManager.GET_DEVICES_OUTPUTS) ?: emptyArray()
            for (info in outputs) {
                val kind = classifyAudioDeviceKind(info) ?: continue
                val id = if (kind == "phone_speaker") "phone_speaker" else info.id.toString()
                val rawName = info.productName?.toString()?.trim().orEmpty()
                val name = when {
                    kind == "phone_speaker" -> "Phone Speaker"
                    rawName.isNotEmpty() -> rawName
                    kind == "bluetooth" -> "Bluetooth Speaker"
                    else -> "Wired Audio"
                }

                // Deduplicate phone speaker or same-named Bluetooth A2DP/SCO profiles
                if (kind == "phone_speaker" && phoneSpeakerEntry != null) continue
                if (kind == "bluetooth" && connectedNames.contains(name.lowercase())) continue

                val entry = mutableMapOf<String, Any>(
                    "id" to id,
                    "name" to name,
                    "kind" to kind,
                    "isConnected" to true,
                    "isActiveRoute" to false,
                    "isPaired" to (kind == "bluetooth")
                )
                devices.add(entry)
                if (kind == "bluetooth") {
                    connectedNames.add(name.lowercase())
                    if (firstConnectedBluetooth == null) firstConnectedBluetooth = entry
                } else if (kind == "wired_headset" && firstConnectedWired == null) {
                    firstConnectedWired = entry
                } else if (kind == "phone_speaker") {
                    phoneSpeakerEntry = entry
                }

                if (preferredId >= 0 && info.id == preferredId) {
                    preferredEntry = entry
                }
            }
        }

        // Append paired (bonded) Bluetooth audio devices not yet connected, when permission is granted.
        if (bluetoothEnabled && hasPermission && btAdapter != null) {
            try {
                for (bonded in btAdapter.bondedDevices.orEmpty()) {
                    val major = bonded.bluetoothClass?.majorDeviceClass
                    val isAudioCapable = major == BluetoothClass.Device.Major.AUDIO_VIDEO ||
                        major == BluetoothClass.Device.Major.WEARABLE ||
                        major == BluetoothClass.Device.Major.UNCATEGORIZED
                    if (!isAudioCapable) continue
                    val name = bonded.name?.trim().orEmpty().ifEmpty { "Bluetooth Device" }
                    if (connectedNames.contains(name.lowercase())) continue
                    connectedNames.add(name.lowercase())
                    devices.add(
                        mutableMapOf(
                            "id" to "bt_${bonded.address}",
                            "name" to name,
                            "kind" to "bluetooth",
                            "isConnected" to false,
                            "isActiveRoute" to false,
                            "isPaired" to true
                        )
                    )
                }
            } catch (_: SecurityException) {}
        }

        val resolvedPhoneSpeaker: MutableMap<String, Any> = phoneSpeakerEntry ?: mutableMapOf<String, Any>(
            "id" to "phone_speaker",
            "name" to "Phone Speaker",
            "kind" to "phone_speaker",
            "isConnected" to true,
            "isActiveRoute" to false,
            "isPaired" to false
        ).also { devices.add(it) }

        val active = preferredEntry ?: firstConnectedBluetooth ?: firstConnectedWired ?: resolvedPhoneSpeaker
        active["isActiveRoute"] = true

        // Sort: Bluetooth connected first, then paired Bluetooth, then wired, then phone speaker.
        devices.sortWith(
            compareByDescending<MutableMap<String, Any>> { it["isActiveRoute"] == true }
                .thenByDescending { it["kind"] == "bluetooth" && it["isConnected"] == true }
                .thenByDescending { it["kind"] == "bluetooth" }
                .thenBy { it["kind"] == "phone_speaker" }
        )

        return mapOf(
            "activeDevice" to active,
            "availableDevices" to devices,
            "bluetoothEnabled" to bluetoothEnabled,
            "permissionRequired" to permissionRequired,
            "canOpenNativeRoutePicker" to true
        )
    }

    private fun classifyAudioDeviceKind(info: AudioDeviceInfo): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val type = info.type
        if (type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
            type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO
        ) {
            return "bluetooth"
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            type == AudioDeviceInfo.TYPE_HEARING_AID
        ) {
            return "bluetooth"
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            (type == AudioDeviceInfo.TYPE_BLE_HEADSET || type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
        ) {
            return "bluetooth"
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            type == AudioDeviceInfo.TYPE_BLE_BROADCAST
        ) {
            return "bluetooth"
        }
        if (type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
            type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
            type == AudioDeviceInfo.TYPE_USB_DEVICE ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && type == AudioDeviceInfo.TYPE_USB_HEADSET)
        ) {
            return "wired_headset"
        }
        if (type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER) {
            return "phone_speaker"
        }
        return null
    }

    private fun selectAudioOutputDevice(deviceId: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val outputs = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)

        val target: AudioDeviceInfo? = if (deviceId == "phone_speaker") {
            outputs.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
        } else {
            val numericId = deviceId.toIntOrNull() ?: return false
            outputs.firstOrNull { it.id == numericId }
        }

        if (target == null) return false
        HushGlowAudioService.setPreferredOutputDevice(this, target.id)
        notifyAudioRouteChanged()
        return true
    }

    private fun openMediaOutputPickerOrBluetoothSettings(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val panelIntent = Intent(Settings.Panel.ACTION_VOLUME)
                if (panelIntent.resolveActivity(packageManager) != null) {
                    startActivity(panelIntent)
                    return true
                }
            } catch (_: Exception) {}
        }
        return openSystemBluetoothSettings()
    }

    private fun openSystemBluetoothSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun withMicPermission(onGranted: () -> Unit, onDenied: () -> Unit) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            onGranted()
            return
        }
        pendingMicAction = onGranted
        pendingMicDenied = onDenied
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_RECORD_AUDIO)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val action = if (granted) pendingMicAction else pendingMicDenied
            pendingMicAction = null
            pendingMicDenied = null
            action?.invoke()
        } else if (requestCode == REQ_BLUETOOTH_CONNECT) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val callback = pendingBluetoothResult
            pendingBluetoothResult = null
            callback?.invoke(granted)
            notifyAudioRouteChanged()
        }
    }
}
