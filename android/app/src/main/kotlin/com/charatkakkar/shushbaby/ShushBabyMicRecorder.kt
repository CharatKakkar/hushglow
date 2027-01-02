package com.charatkakkar.shushbaby

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * On-demand Android microphone handler for:
 * 1. 3-second Crib Decibel Check (strictly in-memory, never stored).
 * 2. 3-10 second Record Your Shush capture with silence trimming,
 *    400ms equal-power crossfade looping, and RMS loudness normalization.
 */
class ShushBabyMicRecorder(private val storageDir: File) {

    companion object {
        private const val SAMPLE_RATE = 44100
    }

    private val recordingShush = AtomicBoolean(false)
    private var shushThread: Thread? = null
    private val shushChunks = ArrayList<Float>()

    @SuppressLint("MissingPermission")
    fun sampleDecibels(durationMs: Int): Map<String, Any> {
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val bufferSize = max(2048, minBuf)
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            bufferSize
        )

        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            return emptyMap()
        }
        var prevIn = 0.0
        var prevOut = 0.0
        val pcm = ShortArray(2048)
        val readings = ArrayList<Double>()
        val endTime = System.currentTimeMillis() + max(500, durationMs)

        try {
            recorder.startRecording()
            while (System.currentTimeMillis() < endTime) {
                val read = recorder.read(pcm, 0, pcm.size)
                if (read < 0) break
                if (read == 0) continue

                var sumSq = 0.0
                for (i in 0 until read) {
                    val x = pcm[i] / 32768.0
                    val y = 0.94 * (prevOut + x - prevIn)
                    prevIn = x
                    prevOut = y
                    sumSq += y * y
                }
                val rms = sqrt(sumSq / read)
                val dbA = if (rms > 1e-7) {
                    (20.0 * log10(rms) + 96.0).coerceIn(25.0, 110.0)
                } else {
                    25.0
                }
                readings.add(dbA)
            }
        } finally {
            try {
                recorder.stop()
                recorder.release()
            } catch (_: Exception) {}
        }

        if (readings.isEmpty()) return emptyMap()
        val avg = readings.average()
        val peak = readings.maxOrNull() ?: avg
        return mapOf(
            "averageDbA" to avg,
            "peakDbA" to peak,
            "samples" to readings
        )
    }

    @SuppressLint("MissingPermission")
    fun startShushRecording(): Boolean {
        if (recordingShush.getAndSet(true)) return true
        synchronized(shushChunks) { shushChunks.clear() }

        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            max(4096, minBuf)
        )

        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            recordingShush.set(false)
            return false
        }

        shushThread = Thread {
            val pcm = ShortArray(2048)
            try {
                recorder.startRecording()
                while (recordingShush.get()) {
                    val read = recorder.read(pcm, 0, pcm.size)
                    if (read < 0) break
                    if (read == 0) continue
                    synchronized(shushChunks) {
                        for (i in 0 until read) {
                            shushChunks.add(pcm[i] / 32768f)
                        }
                    }
                }
            } finally {
                try {
                    recorder.stop()
                    recorder.release()
                } catch (_: Exception) {}
            }
        }.apply { start() }
        return true
    }

    fun stopShushRecording(slotId: String): Map<String, Any>? {
        recordingShush.set(false)
        shushThread?.join(1500)
        shushThread = null

        val raw: FloatArray = synchronized(shushChunks) {
            val arr = FloatArray(shushChunks.size) { shushChunks[it] }
            shushChunks.clear()
            arr
        }

        if (raw.size < SAMPLE_RATE * 3) return null // PRD FR-7: min 3 s
        val processed = processShushLoop(raw)
        if (!storageDir.exists()) storageDir.mkdirs()
        val outFile = File(storageDir, "$slotId.wav")
        writeWav16(outFile, processed)

        return mapOf(
            "filePath" to outFile.absolutePath,
            "durationSeconds" to (processed.size.toDouble() / SAMPLE_RATE)
        )
    }

    private fun processShushLoop(samples: FloatArray): FloatArray {
        val threshold = 0.015f
        val pad = (SAMPLE_RATE * 0.02).toInt()
        var start = 0
        while (start < samples.size && abs(samples[start]) < threshold) start++
        val trimmed = if (start < samples.size) {
            var end = samples.size - 1
            while (end > start && abs(samples[end]) < threshold) end--
            val s = max(0, start - pad)
            val e = min(samples.size, end + 1 + pad)
            samples.copyOfRange(s, e)
        } else {
            samples
        }

        val desiredFade = (SAMPLE_RATE * 0.4).toInt()
        val fadeSamples = min(desiredFade, trimmed.size / 4)
        val looped = if (fadeSamples >= 2) {
            val outLen = trimmed.size - fadeSamples
            val out = FloatArray(outLen)
            for (i in fadeSamples until outLen) out[i] = trimmed[i]
            for (i in 0 until fadeSamples) {
                val angle = (i.toDouble() / fadeSamples.toDouble()) * (PI / 2.0)
                val v = trimmed[i] * sin(angle).toFloat() + trimmed[outLen + i] * cos(angle).toFloat()
                out[i] = v.coerceIn(-0.98f, 0.98f)
            }
            out
        } else {
            trimmed
        }

        var sumSq = 0.0
        for (s in looped) sumSq += s * s
        val rms = sqrt(sumSq / max(1, looped.size))
        if (rms < 1e-6) return looped
        val gain = (0.14 / rms).coerceIn(0.1, 6.0).toFloat()
        return FloatArray(looped.size) { i -> (looped[i] * gain).coerceIn(-0.95f, 0.95f) }
    }

    private fun writeWav16(file: File, samples: FloatArray) {
        val dataSize = samples.size * 2
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RIFF".toByteArray())
            putInt(36 + dataSize)
            put("WAVE".toByteArray())
            put("fmt ".toByteArray())
            putInt(16)
            putShort(1)
            putShort(1)
            putInt(SAMPLE_RATE)
            putInt(SAMPLE_RATE * 2)
            putShort(2)
            putShort(16)
            put("data".toByteArray())
            putInt(dataSize)
        }.array()

        val pcmBytes = ByteBuffer.allocate(dataSize).order(ByteOrder.LITTLE_ENDIAN)
        for (s in samples) {
            val v = (s.coerceIn(-1f, 1f) * 32767f).toInt().coerceIn(-32768, 32767).toShort()
            pcmBytes.putShort(v)
        }

        FileOutputStream(file).use { out ->
            out.write(header)
            out.write(pcmBytes.array())
        }
    }
}
