package com.charatkakkar.shushbaby

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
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
 * On-demand Android microphone & audio import handler for:
 * 1. 3-second Crib Decibel Check (strictly in-memory, never stored).
 * 2. 3-10 second Record Your Shush capture with silence trimming,
 *    400ms equal-power crossfade looping, and RMS loudness normalization.
 * 3. On-device audio file import (MP3/M4A/AAC/WAV/FLAC/OGG) decoded to a
 *    seamless 44.1 kHz mono WAV loop.
 */
class ShushBabyMicRecorder(private val storageDir: File) {

    companion object {
        private const val SAMPLE_RATE = 44100
        private const val MAX_IMPORT_SECONDS = 600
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

    /**
     * Decodes a user-selected audio file (mp3/m4a/aac/wav/flac/ogg) on-device,
     * downmixes to mono 44.1 kHz, applies seamless crossfade looping & loudness
     * normalization, and writes a local 16-bit PCM WAV file.
     */
    fun importAudioFile(sourcePath: String, slotId: String): Map<String, Any>? {
        val srcFile = File(sourcePath)
        if (!srcFile.exists() || srcFile.length() == 0L) return null

        val decoded = decodeAudioFileToMono44100(sourcePath) ?: return null
        if (decoded.size < SAMPLE_RATE) return null

        val processed = processShushLoop(decoded)
        if (!storageDir.exists()) storageDir.mkdirs()
        val outFile = File(storageDir, "$slotId.wav")
        writeWav16(outFile, processed)

        return mapOf(
            "filePath" to outFile.absolutePath,
            "durationSeconds" to (processed.size.toDouble() / SAMPLE_RATE)
        )
    }

    private fun decodeAudioFileToMono44100(sourcePath: String): FloatArray? {
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            extractor.setDataSource(sourcePath)
            var trackIndex = -1
            var format: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                val mime = f.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    trackIndex = i
                    format = f
                    break
                }
            }
            if (trackIndex < 0 || format == null) return null

            val mime = format.getString(MediaFormat.KEY_MIME) ?: return null
            var srcRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
            val maxSourceFrames = srcRate.toLong() * MAX_IMPORT_SECONDS

            extractor.selectTrack(trackIndex)
            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val monoList = ArrayList<Float>(min(srcRate * 30, 1_500_000))
            val info = MediaCodec.BufferInfo()
            var sawInputEOS = false
            var sawOutputEOS = false

            while (!sawOutputEOS && monoList.size < maxSourceFrames) {
                if (!sawInputEOS) {
                    val inIndex = codec.dequeueInputBuffer(10_000)
                    if (inIndex >= 0) {
                        val inBuf = codec.getInputBuffer(inIndex) ?: continue
                        val sampleSize = extractor.readSampleData(inBuf, 0)
                        if (sampleSize < 0) {
                            codec.queueInputBuffer(inIndex, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            sawInputEOS = true
                        } else {
                            codec.queueInputBuffer(inIndex, 0, sampleSize, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }

                val outIndex = codec.dequeueOutputBuffer(info, 10_000)
                when {
                    outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val outFmt = codec.outputFormat
                        if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                            srcRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        }
                        if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                            channels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
                        }
                    }
                    outIndex >= 0 -> {
                        val outBuf = codec.getOutputBuffer(outIndex)
                        if (outBuf != null && info.size > 0) {
                            outBuf.position(info.offset)
                            outBuf.limit(info.offset + info.size)
                            val shortBuf = outBuf.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                            val frames = shortBuf.remaining() / channels
                            for (f in 0 until frames) {
                                if (monoList.size >= maxSourceFrames) break
                                var acc = 0f
                                for (c in 0 until channels) {
                                    acc += shortBuf.get() / 32768f
                                }
                                monoList.add(acc / channels)
                            }
                        }
                        codec.releaseOutputBuffer(outIndex, false)
                        if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            sawOutputEOS = true
                        }
                    }
                }
            }

            if (monoList.isEmpty()) return null
            val mono = FloatArray(monoList.size) { monoList[it] }
            return linearResample(mono, srcRate, SAMPLE_RATE)
        } catch (_: Exception) {
            return null
        } finally {
            try { codec?.stop() } catch (_: Exception) {}
            try { codec?.release() } catch (_: Exception) {}
            try { extractor.release() } catch (_: Exception) {}
        }
    }

    private fun linearResample(samples: FloatArray, srcRate: Int, dstRate: Int): FloatArray {
        if (samples.isEmpty() || srcRate == dstRate || srcRate <= 0) return samples
        val outCount = (samples.size.toDouble() * dstRate / srcRate).toInt()
        if (outCount <= 0) return FloatArray(0)
        val out = FloatArray(outCount)
        val ratio = srcRate.toDouble() / dstRate.toDouble()
        for (i in 0 until outCount) {
            val pos = i * ratio
            val i0 = min(samples.size - 1, pos.toInt())
            val i1 = min(samples.size - 1, i0 + 1)
            val frac = (pos - i0).toFloat()
            out[i] = samples[i0] * (1f - frac) + samples[i1] * frac
        }
        return out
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
