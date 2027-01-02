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
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.random.Random

/**
 * Independent real-time DSP voice supporting all 18 built-in sleep sounds.
 */
private class SoundVoiceDsp(private val sampleRate: Float = 44100f) {
    private val rng = Random.Default

    private var b0 = 0f; private var b1 = 0f; private var b2 = 0f; private var b3 = 0f
    private var b4 = 0f; private var b5 = 0f; private var b6 = 0f
    private var brownLast = 0f
    private var lpA = 0f; private var lpB = 0f; private var lpC = 0f
    private var hpPrevIn = 0f; private var hpPrevOut = 0f
    private var phaseA = 0.0; private var phaseB = 0.0; private var phaseC = 0.0
    private var crackleEnv = 0f
    private var sampleCounter = 0

    private fun whiteNoise(): Float = rng.nextFloat() * 2f - 1f

    private fun advancePhaseA(hz: Double): Double {
        phaseA += (2.0 * PI * hz) / sampleRate
        if (phaseA >= 2.0 * PI) phaseA -= 2.0 * PI
        return phaseA
    }

    private fun advancePhaseB(hz: Double): Double {
        phaseB += (2.0 * PI * hz) / sampleRate
        if (phaseB >= 2.0 * PI) phaseB -= 2.0 * PI
        return phaseB
    }

    private fun advancePhaseC(hz: Double): Double {
        phaseC += (2.0 * PI * hz) / sampleRate
        if (phaseC >= 2.0 * PI) phaseC -= 2.0 * PI
        return phaseC
    }

    fun nextSample(soundId: String): Float = when (soundId) {
        "white_noise" -> whiteNoise() * 0.26f
        "pink_noise" -> nextPink()
        "green_noise" -> nextGreen()
        "soft_shush" -> nextSoftShush()
        "ocean_waves" -> nextOcean()
        "gentle_rain" -> nextRain()
        "rain_thunder" -> nextRainThunder()
        "fan_hum" -> nextFan()
        "hair_dryer" -> nextHairDryer()
        "soft_wind" -> nextWind()
        "babbling_brook" -> nextBrook()
        "campfire" -> nextCampfire()
        "car_ride" -> nextCarRide()
        "train_ride" -> nextTrainRide()
        "washing_machine" -> nextWashingMachine()
        "heartbeat" -> nextHeartbeatBed()
        "womb" -> nextWomb()
        else -> nextBrown()
    }

    fun nextBrown(): Float {
        val white = whiteNoise()
        brownLast = (brownLast * 0.988f + white * 0.045f).coerceIn(-1f, 1f)
        return (brownLast * 0.82f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextPink(): Float {
        val white = whiteNoise()
        b0 = 0.99886f * b0 + white * 0.0555179f
        b1 = 0.99332f * b1 + white * 0.0750759f
        b2 = 0.96900f * b2 + white * 0.1538520f
        b3 = 0.86650f * b3 + white * 0.3104856f
        b4 = 0.55000f * b4 + white * 0.5329522f
        b5 = -0.7616f * b5 - white * 0.0168980f
        val pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362f
        b6 = white * 0.115926f
        return (pink * 0.048f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextGreen(): Float {
        val white = whiteNoise()
        lpA += 0.14f * (white - lpA)
        val hp = 0.965f * (hpPrevOut + lpA - hpPrevIn)
        hpPrevIn = lpA
        hpPrevOut = hp
        return (hp * 1.15f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextSoftShush(): Float {
        val white = whiteNoise()
        val hp = 0.92f * (hpPrevOut + white - hpPrevIn)
        hpPrevIn = white
        hpPrevOut = hp
        lpA += 0.24f * (hp - lpA)
        val wave = 0.5 - 0.5 * cos(advancePhaseA(0.45))
        val env = (0.28 + 0.72 * wave.pow(1.35)).toFloat()
        return (lpA * env * 0.42f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextOcean(): Float {
        lpA += 0.06f * (whiteNoise() - lpA)
        val wave = 0.5 - 0.5 * cos(advancePhaseA(0.11))
        val env = (0.35 + 0.65 * wave.pow(1.5)).toFloat()
        return (lpA * env * 2.6f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextRain(): Float {
        val white = whiteNoise()
        lpA += 0.03f * (white - lpA)
        return ((white - lpA) * 0.28f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextRainThunder(): Float {
        val white = whiteNoise()
        lpA += 0.04f * (white - lpA)
        val rain = (white - lpA) * 0.22f
        brownLast = (brownLast * 0.992f + white * 0.035f).coerceIn(-1f, 1f)
        lpB += 0.015f * (brownLast - lpB)
        val s = sin(advancePhaseA(1.0 / 16.0))
        val swell = if (s > 0.0) s.pow(10.0).toFloat() else 0f
        val thunder = lpB * swell * 2.2f
        return (rain + thunder).coerceIn(-0.98f, 0.98f)
    }

    private fun nextFan(): Float {
        lpA += 0.12f * (whiteNoise() - lpA)
        val hum = (sin(advancePhaseA(120.0)) * 0.03).toFloat()
        return (lpA * 1.6f + hum).coerceIn(-0.98f, 0.98f)
    }

    private fun nextHairDryer(): Float {
        lpA += 0.35f * (whiteNoise() - lpA)
        return (lpA * 0.38f * 1.7f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextWind(): Float {
        lpA += 0.03f * (whiteNoise() - lpA)
        val slow = 0.5 - 0.5 * cos(advancePhaseA(0.07))
        val gust = 0.5 - 0.5 * cos(advancePhaseB(0.19))
        val env = (0.4 + 0.3 * slow + 0.3 * gust).toFloat()
        return (lpA * env * 4.5f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextBrook(): Float {
        val white = whiteNoise()
        lpA += 0.16f * (white - lpA)
        lpB += 0.025f * (white - lpB)
        lpC += 0.38f * (white - lpC)
        val flowMod = (0.78 + 0.22 * sin(advancePhaseA(0.23))).toFloat()
        val rippleMod = (0.45 + 0.55 * (0.5 - 0.5 * cos(advancePhaseB(0.85)))).toFloat()
        val flow = (lpA - lpB) * flowMod * 0.85f
        val trickle = (lpC - lpA) * rippleMod * 0.45f
        return (flow + trickle).coerceIn(-0.98f, 0.98f)
    }

    private fun nextCampfire(): Float {
        val white = whiteNoise()
        brownLast = (brownLast * 0.989f + white * 0.042f).coerceIn(-1f, 1f)
        lpA += 0.05f * (brownLast - lpA)
        lpB += 0.22f * (white - lpB)
        crackleEnv *= 0.996f
        if (rng.nextFloat() < 0.00045f) {
            crackleEnv = 0.18f + rng.nextFloat() * 0.38f
        }
        val crackle = (white - lpB) * crackleEnv * 0.42f
        return (lpA * 1.15f + crackle).coerceIn(-0.98f, 0.98f)
    }

    private fun nextCarRide(): Float {
        val white = whiteNoise()
        brownLast = (brownLast * 0.990f + white * 0.040f).coerceIn(-1f, 1f)
        lpA += 0.07f * (brownLast - lpA)
        lpB += 0.22f * (white - lpB)
        val sway = (0.92 + 0.08 * sin(advancePhaseC(0.35))).toFloat()
        val hum = (sin(advancePhaseA(62.0)) * 0.025 + sin(advancePhaseB(124.0)) * 0.012).toFloat()
        return ((lpA * 1.05f + lpB * 0.28f) * sway + hum).coerceIn(-0.98f, 0.98f)
    }

    private fun nextTrainRide(): Float {
        val white = whiteNoise()
        brownLast = (brownLast * 0.989f + white * 0.042f).coerceIn(-1f, 1f)
        lpA += 0.06f * (brownLast - lpA)
        lpB += 0.18f * (white - lpB)

        val cycle = (1.15 * sampleRate).toInt()
        val t = (sampleCounter % cycle).toDouble() / sampleRate
        sampleCounter++
        fun railThump(dt: Double): Double {
            if (dt < 0.0) return 0.0
            return exp(-dt * 28.0) * sin(2.0 * PI * 72.0 * dt)
        }
        val pulse = ((railThump(t) + 0.72 * railThump(t - 0.19)) * 0.24).toFloat()
        return (lpA * 0.95f + lpB * 0.20f + pulse).coerceIn(-0.98f, 0.98f)
    }

    private fun nextWashingMachine(): Float {
        val white = whiteNoise()
        brownLast = (brownLast * 0.988f + white * 0.045f).coerceIn(-1f, 1f)
        lpA += 0.20f * (white - lpA)
        lpB += 0.02f * (lpA - lpB)
        val wave = 0.5 - 0.5 * cos(advancePhaseA(0.55))
        val env = (0.42 + 0.58 * wave.pow(1.4)).toFloat()
        val swish = (lpA - lpB) * env * 1.05f
        val motor = (sin(advancePhaseB(96.0)) * 0.03).toFloat() + brownLast * 0.22f
        return (swish + motor).coerceIn(-0.98f, 0.98f)
    }

    private fun nextHeartbeat(): Float {
        val cycle = (0.8 * sampleRate).toInt()
        val t = (sampleCounter % cycle).toDouble() / sampleRate
        sampleCounter++
        fun thump(dt: Double, freq: Double): Double {
            if (dt < 0.0) return 0.0
            return exp(-dt * 26.0) * sin(2.0 * PI * freq * dt)
        }
        return ((thump(t, 55.0) + 0.7 * thump(t - 0.28, 48.0)) * 0.7).toFloat()
    }

    private fun nextHeartbeatBed(): Float {
        lpA += 0.02f * (whiteNoise() - lpA)
        return (nextHeartbeat() + lpA * 0.8f).coerceIn(-0.98f, 0.98f)
    }

    private fun nextWomb(): Float {
        lpA += 0.08f * (nextBrown() - lpA)
        return (lpA * 1.4f + nextHeartbeat() * 0.5f).coerceIn(-0.98f, 0.98f)
    }
}

/**
 * Foreground Media Playback Service for ShushBaby.
 * Synthesizes all 18 built-in sleep sounds and custom 2-sound mixes in real time via AudioTrack
 * and loops user-recorded or imported crossfaded WAV files uninterrupted while screen-off.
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
        const val EXTRA_MIX_PRIMARY = "mixPrimarySoundId"
        const val EXTRA_MIX_SECONDARY = "mixSecondarySoundId"
        const val EXTRA_MIX_BALANCE = "mixBalance"
        const val EXTRA_SOUND_LABEL = "soundLabel"

        private const val CHANNEL_ID = "shushbaby_playback"
        private const val NOTIFICATION_ID = 7001
        private const val SAMPLE_RATE = 44100
    }

    private val running = AtomicBoolean(false)
    private var audioThread: Thread? = null

    @Volatile private var activeSoundId: String = "brown_noise"
    @Volatile private var blendBrown: Boolean = false
    @Volatile private var mixPrimaryId: String = "brown_noise"
    @Volatile private var mixSecondaryId: String = "gentle_rain"
    @Volatile private var mixBalance: Float = 0.5f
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
                val pId = intent.getStringExtra(EXTRA_MIX_PRIMARY)
                val sId = intent.getStringExtra(EXTRA_MIX_SECONDARY)
                val bal = intent.getFloatExtra(EXTRA_MIX_BALANCE, 0.5f).coerceIn(0f, 1f)
                val label = intent.getStringExtra(EXTRA_SOUND_LABEL)

                startForeground(NOTIFICATION_ID, buildNotification(soundId, label))
                synchronized(lifecycleLock) {
                    stopWhenSilent = false
                    val alreadyPlaying = running.get() && currentGain > 0.0002f
                    val mixChanged = soundId.startsWith("custom_mix_") &&
                        (pId != mixPrimaryId || sId != mixSecondaryId || bal != mixBalance)
                    val changed = soundId != activeSoundId ||
                        blend != blendBrown ||
                        mixChanged ||
                        soundId.startsWith("custom_shush_")
                    if (alreadyPlaying && changed) {
                        // Real crossfade: fade out old sound, swap at silence, fade in new.
                        val half = max(50, fadeMs / 2)
                        pendingSwap = PendingSwap(soundId, customPath, blend, pId, sId, bal, volume, half)
                        setGainTarget(0f, half)
                    } else {
                        pendingSwap = null
                        applySound(soundId, customPath, blend, pId, sId, bal)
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
                        pendingSwap = PendingSwap(
                            swap.soundId,
                            swap.customPath,
                            swap.blend,
                            swap.mixPrimaryId,
                            swap.mixSecondaryId,
                            swap.mixBalance,
                            volume,
                            swap.halfMs
                        )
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
        val mixPrimaryId: String?,
        val mixSecondaryId: String?,
        val mixBalance: Float,
        val volume: Float,
        val halfMs: Int
    )

    private val lifecycleLock = Any()
    @Volatile private var pendingSwap: PendingSwap? = null
    @Volatile private var activeCustomPath: String? = null

    private fun applySound(
        soundId: String,
        customPath: String?,
        blend: Boolean,
        pId: String?,
        sId: String?,
        bal: Float
    ) {
        if (soundId.startsWith("custom_shush_") && !customPath.isNullOrEmpty()) {
            loadCustomWav(customPath)
        }
        activeCustomPath = customPath
        activeSoundId = soundId
        blendBrown = blend
        if (!pId.isNullOrEmpty()) mixPrimaryId = pId
        if (!sId.isNullOrEmpty()) mixSecondaryId = sId
        mixBalance = bal.coerceIn(0f, 1f)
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
            val primaryVoice = SoundVoiceDsp(SAMPLE_RATE.toFloat())
            val secondaryVoice = SoundVoiceDsp(SAMPLE_RATE.toFloat())

            var exitedForStop = false
            track.play()

            try {
                while (running.get()) {
                    val swap = pendingSwap
                    if (swap != null && currentGain <= 0.0002f) {
                        synchronized(lifecycleLock) {
                            if (pendingSwap === swap) {
                                applySound(
                                    swap.soundId,
                                    swap.customPath,
                                    swap.blend,
                                    swap.mixPrimaryId,
                                    swap.mixSecondaryId,
                                    swap.mixBalance
                                )
                                pendingSwap = null
                                setGainTarget(swap.volume, swap.halfMs)
                            }
                        }
                    }
                    val sound = activeSoundId
                    val blend = blendBrown
                    val custom = customSamples
                    val pId = mixPrimaryId
                    val sId = mixSecondaryId
                    val angle = mixBalance.toDouble() * (PI / 2.0)
                    val w1 = cos(angle).toFloat()
                    val w2 = sin(angle).toFloat()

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

                        val sample: Float = when {
                            sound.startsWith("custom_shush_") && custom.isNotEmpty() -> {
                                val idx = customIndex % custom.size
                                customIndex = (idx + 1) % custom.size
                                var s = custom[idx]
                                if (blend) {
                                    s = s * 0.82f + secondaryVoice.nextBrown() * 0.25f
                                }
                                s
                            }
                            sound.startsWith("custom_mix_") -> {
                                val s1 = primaryVoice.nextSample(pId)
                                val s2 = secondaryVoice.nextSample(sId)
                                (s1 * w1 + s2 * w2).coerceIn(-0.98f, 0.98f)
                            }
                            else -> primaryVoice.nextSample(sound)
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

    private fun defaultLabel(soundId: String): String = when {
        soundId == "pink_noise" -> "Pink Noise"
        soundId == "white_noise" -> "White Noise"
        soundId == "green_noise" -> "Green Noise"
        soundId == "soft_shush" -> "Soft Shush"
        soundId == "ocean_waves" -> "Ocean Waves"
        soundId == "gentle_rain" -> "Gentle Rain"
        soundId == "rain_thunder" -> "Rain & Thunder"
        soundId == "fan_hum" -> "Fan"
        soundId == "hair_dryer" -> "Hair Dryer"
        soundId == "soft_wind" -> "Soft Wind"
        soundId == "babbling_brook" -> "Babbling Brook"
        soundId == "campfire" -> "Crackling Fire"
        soundId == "car_ride" -> "Car Ride"
        soundId == "train_ride" -> "Train Ride"
        soundId == "washing_machine" -> "Washing Machine"
        soundId == "heartbeat" -> "Heartbeat"
        soundId == "womb" -> "Womb"
        soundId.startsWith("custom_mix_") -> "Custom Mix"
        soundId.startsWith("custom_shush_") -> "My Sound"
        else -> "Brown Noise"
    }

    private fun buildNotification(soundId: String, customLabel: String?): Notification {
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

        val soundLabel = customLabel?.trim().takeUnless { it.isNullOrEmpty() } ?: defaultLabel(soundId)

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
