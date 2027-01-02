package com.charatkakkar.shushbaby

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQ_RECORD_AUDIO = 7010
        private const val REQ_NOTIFICATIONS = 7011
    }

    private lateinit var micRecorder: ShushBabyMicRecorder
    private var pendingMicAction: (() -> Unit)? = null
    private var pendingMicDenied: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        micRecorder = ShushBabyMicRecorder(File(filesDir, "shush_loops"))

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "com.shushbaby/audio").setMethodCallHandler { call, result ->
            when (call.method) {
                "startSound", "switchSound" -> {
                    // Android 13+: ask once, in context, so the playback notification is visible.
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
                    }
                    val intent = Intent(this, ShushBabyAudioService::class.java).apply {
                        action = ShushBabyAudioService.ACTION_START
                        putExtra(ShushBabyAudioService.EXTRA_SOUND_ID, call.argument<String>("soundId") ?: "brown_noise")
                        putExtra(ShushBabyAudioService.EXTRA_VOLUME, (call.argument<Double>("volume") ?: 0.4).toFloat())
                        putExtra(
                            ShushBabyAudioService.EXTRA_FADE_MS,
                            call.argument<Int>("fadeMs") ?: call.argument<Int>("crossfadeMs") ?: 1800
                        )
                        putExtra(ShushBabyAudioService.EXTRA_CUSTOM_PATH, call.argument<String>("customFilePath"))
                        putExtra(ShushBabyAudioService.EXTRA_BLEND_BROWN, call.argument<Boolean>("blendBrownNoise") ?: false)
                        putExtra(ShushBabyAudioService.EXTRA_MIX_PRIMARY, call.argument<String>("mixPrimarySoundId"))
                        putExtra(ShushBabyAudioService.EXTRA_MIX_SECONDARY, call.argument<String>("mixSecondarySoundId"))
                        putExtra(ShushBabyAudioService.EXTRA_MIX_BALANCE, (call.argument<Double>("mixBalance") ?: 0.5).toFloat())
                        putExtra(ShushBabyAudioService.EXTRA_SOUND_LABEL, call.argument<String>("soundLabel"))
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }

                "stopSound" -> {
                    val intent = Intent(this, ShushBabyAudioService::class.java).apply {
                        action = ShushBabyAudioService.ACTION_STOP
                        putExtra(ShushBabyAudioService.EXTRA_FADE_MS, call.argument<Int>("fadeMs") ?: 1800)
                    }
                    startService(intent)
                    result.success(null)
                }

                "setVolume" -> {
                    val intent = Intent(this, ShushBabyAudioService::class.java).apply {
                        action = ShushBabyAudioService.ACTION_SET_VOLUME
                        putExtra(ShushBabyAudioService.EXTRA_VOLUME, (call.argument<Double>("volume") ?: 0.4).toFloat())
                        putExtra(ShushBabyAudioService.EXTRA_FADE_MS, call.argument<Int>("fadeMs") ?: 120)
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

                "importAudioFile" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val slotId = call.argument<String>("slotId")
                    if (sourcePath.isNullOrEmpty() || slotId.isNullOrEmpty()) {
                        result.success(null)
                    } else {
                        Thread {
                            val info = micRecorder.importAudioFile(sourcePath, slotId)
                            runOnUiThread { result.success(info) }
                        }.start()
                    }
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

        MethodChannel(messenger, "com.shushbaby/device").setMethodCallHandler { call, result ->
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

        MethodChannel(messenger, "com.shushbaby/decibel").setMethodCallHandler { call, result ->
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

        MethodChannel(messenger, "com.shushbaby/tip_jar").setMethodCallHandler { call, result ->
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
        }
    }
}
