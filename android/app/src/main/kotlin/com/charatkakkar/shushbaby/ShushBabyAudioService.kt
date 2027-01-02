package com.charatkakkar.shushbaby

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.IBinder
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.random.Random

/**
 * Foreground Media Playback Service for ShushBaby.
 * Synthesizes Brown, Pink, White, and Soft Shush noise in real time via AudioTrack
 * and loops user-recorded crossfaded Shush WAV files uninterrupted while screen-off.
 */
class ShushBabyAudioService : Service() {

    companion object {
        const val ACTION_START = "com.shushbaby.action.START"
        const val ACTION_STOP = "com.shushbaby.action.STOP"
        const val ACTION_SET_VOLUME = "com.shushbaby.action.SET_VOLUME"

        const val EXTRA_SOUND_ID = "soundId"
        const val EXTRA_VOLUME = "volume"
        const val EXTRA_FADE_MS = "fadeMs"
        const val EXTRA_CUSTOM_PATH = "customFilePath"
        const val EXTRA_BLEND_BROWN = "blendBrown"

        private const val CHANNEL_ID = "shushbaby_playback"
        private const val NOTIFICATION_ID = 7001
        private const val SAMPLE_RATE = 44100
    }

    private val running = AtomicBoolean(false)
    private var audioThread: Thread? = null

    @Volatile private var activeSoundId: String = "brown_noise"
    @Volatile private var blendBrown: Boolean = false
    @Volatile private var targetGain: Float = 0.0f
    @Volatile private var currentGain: Float = 0.0f
    @Volatile private var gainStep: Float = 0.0001f
    @Volatile private var stopWhenSilent: Boolean = false
    @Volatile private var customSamples: FloatArray = FloatArray(0)
    @Volatile private var customIndex: Int = 0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val soundId = intent.getStringExtra(EXTRA_SOUND_ID) ?: "brown_noise"
                val volume = intent.getFloatExtra(EXTRA_VOLUME, 0.4f).coerceIn(0f, 1f)
                val fadeMs = intent.getIntExtra(EXTRA_FADE_MS, 1800).coerceAtLeast(50)
                val customPath = intent.getStringExtra(EXTRA_CUSTOM_PATH)
                val blend = intent.getBooleanExtra(EXTRA_BLEND_BROWN, false)

                startForeground(NOTIFICATION_ID, buildNotification(soundId))
                synchronized(lifecycleLock) {
                    stopWhenSilent = false
                    val alreadyPlaying = running.get() && currentGain > 0.0002f
                    val changed = soundId != activeSoundId ||
                        blend != blendBrown ||
                        soundId.startsWith("custom_shush_")
                    if (alreadyPlaying && changed) {
                        // Real crossfade: fade out old sound, swap at silence, fade in new.
                        val half = max(50, fadeMs / 2)
                        pendingSwap = PendingSwap(soundId, customPath, blend, volume, half)
                        setGainTarget(0f, half)
                    } else {
                        pendingSwap = null
                        applySound(soundId, customPath, blend)
                        setGainTarget(volume, fadeMs)
                    }
                    ensureAudioThread()
                }
            }

            ACTION_SET_VOLUME -> {
                val volume = intent.getFloatExtra(EXTRA_VOLUME, 0.4f).coerceIn(0f, 1f)
                val fadeMs = intent.getIntExtra(EXTRA_FADE_MS, 120).coerceAtLeast(30)
                synchronized(lifecycleLock) {
                    val swap = pendingSwap
                    if (swap != null) {
                        // Mid-crossfade: keep fading out, apply new volume after the swap.
                        pendingSwap = PendingSwap(swap.soundId, swap.customPath, swap.blend, volume, swap.halfMs)
                    } else {
                        setGainTarget(volume, fadeMs)
                    }
                }
            }

            ACTION_STOP -> {
                val fadeMs = intent.getIntExtra(EXTRA_FADE_MS, 1800).coerceAtLeast(50)
                synchronized(lifecycleLock) {
                    pendingSwap = null
                    stopWhenSilent = true
                    setGainTarget(0f, fadeMs)
                }
            }
        }
        return START_STICKY
    }

    private class PendingSwap(
        val soundId: String,
        val customPath: String?,
        val blend: Boolean,
        val volume: Float,
        val halfMs: Int
    )

    private val lifecycleLock = Any()
    @Volatile private var pendingSwap: PendingSwap? = null
    @Volatile private var activeCustomPath: String? = null

    private fun applySound(soundId: String, customPath: String?, blend: Boolean) {
        if (soundId.startsWith("custom_shush_") && !customPath.isNullOrEmpty()) {
            loadCustomWav(customPath)
        }
        activeCustomPath = customPath
        activeSoundId = soundId
        blendBrown = blend
    }

    private fun setGainTarget(target: Float, fadeMs: Int) {
        targetGain = target
        val samples = max(1f, SAMPLE_RATE * (fadeMs / 1000f))
        gainStep = max(0.00002f, abs(targetGain - currentGain) / samples)
    }

    private fun ensureAudioThread() {
        synchronized(lifecycleLock) {
            if (running.getAndSet(true)) return
        }

        audioThread = Thread {
            val minBuf = AudioTrack.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val bufferFrames = max(2048, minBuf / 2)
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(SAMPLE_RATE)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setBufferSizeInBytes(bufferFrames * 2)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()

            val pcm = ShortArray(bufferFrames)
            val rng = Random.Default

            var b0 = 0f; var b1 = 0f; var b2 = 0f; var b3 = 0f; var b4 = 0f; var b5 = 0f; var b6 = 0f
            var brownLast = 0f
            var shushLp = 0f; var shushHpIn = 0f; var shushHpOut = 0f
            var shushPhase = 0.0
            val phaseInc = (2.0 * Math.PI * 0.45) / SAMPLE_RATE

            var exitedForStop = false
            track.play()

            try {
                while (running.get()) {
                    val swap = pendingSwap
                    if (swap != null && currentGain <= 0.0002f) {
                        synchronized(lifecycleLock) {
                            if (pendingSwap === swap) {
                                applySound(swap.soundId, swap.customPath, swap.blend)
                                pendingSwap = null
                                setGainTarget(swap.volume, swap.halfMs)
                            }
                        }
                    }
                    val sound = activeSoundId
                    val blend = blendBrown
                    val custom = customSamples

                    for (i in pcm.indices) {
                        val tgt = targetGain
                        val step = gainStep
                        currentGain = when {
                            currentGain < tgt -> min(tgt, currentGain + step)
                            currentGain > tgt -> max(tgt, currentGain - step)
                            else -> currentGain
                        }

                        if (currentGain <= 0.0001f) {
                            pcm[i] = 0
                            continue
                        }

                        val white = rng.nextFloat() * 2f - 1f
                        val sample: Float = when {
                            sound.startsWith("custom_shush_") && custom.isNotEmpty() -> {
                                val idx = customIndex % custom.size
                                customIndex = (idx + 1) % custom.size
                                var s = custom[idx]
                                if (blend) {
                                    brownLast = (brownLast * 0.988f + white * 0.045f).coerceIn(-1f, 1f)
                                    s = s * 0.82f + (brownLast * 0.82f) * 0.25f
                                }
                                s
                            }
                            sound == "white_noise" -> white * 0.26f
                            sound == "pink_noise" -> {
                                b0 = 0.99886f * b0 + white * 0.0555179f
                                b1 = 0.99332f * b1 + white * 0.0750759f
                                b2 = 0.96900f * b2 + white * 0.1538520f
                                b3 = 0.86650f * b3 + white * 0.3104856f
                                b4 = 0.55000f * b4 + white * 0.5329522f
                                b5 = -0.7616f * b5 - white * 0.0168980f
                                val pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362f
                                b6 = white * 0.115926f
                                (pink * 0.048f).coerceIn(-0.98f, 0.98f)
                            }
                            sound == "soft_shush" -> {
                                val hp = 0.92f * (shushHpOut + white - shushHpIn)
                                shushHpIn = white
                                shushHpOut = hp
                                shushLp += 0.24f * (hp - shushLp)
                                val wave = 0.5 - 0.5 * cos(shushPhase)
                                val env = (0.28 + 0.72 * wave.pow(1.35)).toFloat()
                                shushPhase += phaseInc
                                if (shushPhase >= 2.0 * Math.PI) shushPhase -= 2.0 * Math.PI
                                (shushLp * env * 0.42f).coerceIn(-0.98f, 0.98f)
                            }
                            else -> {
                                brownLast = (brownLast * 0.988f + white * 0.045f).coerceIn(-1f, 1f)
                                (brownLast * 0.82f).coerceIn(-0.98f, 0.98f)
                            }
                        }

                        val scaled = (sample * currentGain).coerceIn(-0.98f, 0.98f)
                        pcm[i] = (scaled * 32767f).toInt().toShort()
                    }

                    track.write(pcm, 0, pcm.size)

                    if (stopWhenSilent && currentGain <= 0.0002f) {
                        // Decide exit atomically so a concurrent START can't be killed.
                        synchronized(lifecycleLock) {
                            if (stopWhenSilent) {
                                running.set(false)
                                exitedForStop = true
                            }
                        }
                        if (exitedForStop) break
                    }
                }
            } finally {
                try {
                    track.stop()
                    track.release()
                } catch (_: Exception) {}
                if (exitedForStop) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                }
            }
        }.apply {
            name = "ShushBaby-DSP"
            priority = Thread.MAX_PRIORITY
            start()
        }
    }

    private fun loadCustomWav(path: String) {
        val file = File(path)
        if (!file.exists() || file.length() <= 44) return
        try {
            val bytes = file.readBytes()
            val bb = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
            // Walk RIFF chunks to locate "data" rather than assuming a 44-byte header.
            var pos = 12
            var dataStart = -1
            var dataLen = 0
            while (pos + 8 <= bytes.size) {
                val id = String(bytes, pos, 4, Charsets.US_ASCII)
                val len = bb.getInt(pos + 4)
                if (id == "data") {
                    dataStart = pos + 8
                    dataLen = minOf(len.toLong() and 0xFFFFFFFFL, (bytes.size - dataStart).toLong()).toInt()
                    break
                }
                pos += 8 + len + (len and 1)
            }
            if (dataStart < 0 || dataLen < 2) return
            val shortBuf = ByteBuffer.wrap(bytes, dataStart, dataLen).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
            val floats = FloatArray(shortBuf.remaining())
            for (i in floats.indices) floats[i] = shortBuf.get(i) / 32768f
            customSamples = floats
            customIndex = 0
        } catch (_: Exception) {}
    }

    private fun buildNotification(soundId: String): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "ShushBaby Sleep Sound",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                setShowBadge(false)
                setSound(null, null)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }

        val soundLabel = when {
            soundId == "pink_noise" -> "Pink Noise"
            soundId == "white_noise" -> "White Noise"
            soundId == "soft_shush" -> "Soft Shush"
            soundId.startsWith("custom_shush_") -> "My Shush"
            else -> "Brown Noise"
        }

        val stopIntent = Intent(this, ShushBabyAudioService::class.java).apply {
            action = ACTION_STOP
            putExtra(EXTRA_FADE_MS, 1000)
        }
        val stopPending = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("ShushBaby")
            .setContentText("Playing $soundLabel")
            .setSmallIcon(android.R.drawable.ic_lock_silent_mode_off)
            .setOngoing(true)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Fade Out",
                    stopPending
                ).build()
            )
            .build()
    }

    override fun onDestroy() {
        running.set(false)
        super.onDestroy()
    }
}
