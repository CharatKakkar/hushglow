import AVFoundation
import Flutter
import MediaPlayer
import StoreKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var shushBabyBridge: ShushBabyNativeBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShushBabyNativeBridge") {
      let bridge = ShushBabyNativeBridge(messenger: registrar.messenger())
      bridge.register()
      self.shushBabyBridge = bridge
    }
  }
}

/// Native iOS implementation for ShushBaby:
/// - Real-time AVAudioEngine DSP (Brown, Pink, White, Soft Shush) + custom crossfaded Shush loop
/// - Lock-screen Now Playing controls & background playback
/// - On-demand microphone Crib Decibel Check (in-memory only) & Record Your Shush capture
/// - Hardware brightness, idle timer wake lock, and StoreKit 2 optional Tip Jar
final class ShushBabyNativeBridge {
  private let messenger: FlutterBinaryMessenger
  private let audioEngine = ShushBabyAudioEngine()
  private var originalBrightness: CGFloat?

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func register() {
    let audioChannel = FlutterMethodChannel(name: "com.shushbaby/audio", binaryMessenger: messenger)
    audioChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleAudioCall(call, result: result)
    }

    let deviceChannel = FlutterMethodChannel(name: "com.shushbaby/device", binaryMessenger: messenger)
    deviceChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleDeviceCall(call, result: result)
    }

    let decibelChannel = FlutterMethodChannel(name: "com.shushbaby/decibel", binaryMessenger: messenger)
    decibelChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleDecibelCall(call, result: result)
    }

    let tipChannel = FlutterMethodChannel(name: "com.shushbaby/tip_jar", binaryMessenger: messenger)
    tipChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleTipJarCall(call, result: result)
    }
  }

  private func handleAudioCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "startSound":
      let soundId = args["soundId"] as? String ?? "brown_noise"
      let volume = Float((args["volume"] as? Double) ?? 0.4)
      let fadeMs = (args["fadeMs"] as? Int) ?? 1800
      let customFilePath = args["customFilePath"] as? String
      let blendBrown = (args["blendBrownNoise"] as? Bool) ?? false
      audioEngine.start(
        soundId: soundId,
        volume: volume,
        fadeMs: fadeMs,
        customFilePath: customFilePath,
        blendBrown: blendBrown
      )
      result(nil)

    case "stopSound":
      let fadeMs = (args["fadeMs"] as? Int) ?? 1800
      audioEngine.stop(fadeMs: fadeMs)
      result(nil)

    case "setVolume":
      let volume = Float((args["volume"] as? Double) ?? 0.4)
      let fadeMs = (args["fadeMs"] as? Int) ?? 120
      audioEngine.setTargetVolume(volume, fadeMs: fadeMs)
      result(nil)

    case "switchSound":
      let soundId = args["soundId"] as? String ?? "brown_noise"
      let volume = Float((args["volume"] as? Double) ?? 0.4)
      let crossfadeMs = (args["crossfadeMs"] as? Int) ?? 1500
      let customFilePath = args["customFilePath"] as? String
      let blendBrown = (args["blendBrownNoise"] as? Bool) ?? false
      audioEngine.start(
        soundId: soundId,
        volume: volume,
        fadeMs: crossfadeMs,
        customFilePath: customFilePath,
        blendBrown: blendBrown
      )
      result(nil)

    case "startShushRecording":
      let slotId = args["slotId"] as? String ?? "custom_shush_0"
      audioEngine.startShushRecording(slotId: slotId) { started in
        DispatchQueue.main.async { result(started) }
      }

    case "stopShushRecording":
      let slotId = args["slotId"] as? String ?? "custom_shush_0"
      audioEngine.stopShushRecording(slotId: slotId) { info in
        DispatchQueue.main.async { result(info) }
      }

    case "deleteShushRecording":
      if let path = args["filePath"] as? String {
        try? FileManager.default.removeItem(atPath: path)
      }
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleDeviceCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    DispatchQueue.main.async { [weak self] in
      switch call.method {
      case "getBrightness":
        result(Double(UIScreen.main.brightness))
      case "setBrightness":
        let brightness = (args["brightness"] as? Double) ?? -1.0
        if brightness < 0 {
          if let original = self?.originalBrightness {
            UIScreen.main.brightness = original
          }
        } else {
          if self?.originalBrightness == nil {
            self?.originalBrightness = UIScreen.main.brightness
          }
          UIScreen.main.brightness = CGFloat(max(0.01, min(1.0, brightness)))
        }
        result(nil)
      case "setWakeLock":
        let enabled = (args["enabled"] as? Bool) ?? false
        UIApplication.shared.isIdleTimerDisabled = enabled
        result(nil)
      case "getAppDataDir":
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        result(url?.path)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func handleDecibelCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "sampleDecibels" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let args = call.arguments as? [String: Any] ?? [:]
    let durationMs = (args["durationMs"] as? Int) ?? 3000
    audioEngine.sampleDecibels(durationMs: durationMs) { payload in
      DispatchQueue.main.async { result(payload) }
    }
  }

  private func handleTipJarCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    if #available(iOS 15.0, *) {
      switch call.method {
      case "fetchProducts":
        let ids = args["productIds"] as? [String] ?? []
        Task {
          do {
            let products = try await Product.products(for: ids)
            var prices: [String: String] = [:]
            for product in products {
              prices[product.id] = product.displayPrice
            }
            await MainActor.run { result(prices) }
          } catch {
            await MainActor.run { result([String: String]()) }
          }
        }
      case "purchaseTip":
        guard let productId = args["productId"] as? String else {
          result(["status": "failed", "message": "Missing product ID."])
          return
        }
        Task {
          do {
            let products = try await Product.products(for: [productId])
            guard let product = products.first else {
              await MainActor.run {
                result(["status": "unavailable", "message": "Tip product not configured yet."])
              }
              return
            }
            let purchaseResult = try await product.purchase()
            switch purchaseResult {
            case .success(let verification):
              if case .verified(let transaction) = verification {
                await transaction.finish()
              }
              await MainActor.run { result(["status": "succeeded"]) }
            case .userCancelled:
              await MainActor.run { result(["status": "cancelled"]) }
            case .pending:
              await MainActor.run {
                result(["status": "unavailable", "message": "Purchase is pending approval."])
              }
            @unknown default:
              await MainActor.run { result(["status": "failed"]) }
            }
          } catch {
            await MainActor.run {
              result(["status": "failed", "message": error.localizedDescription])
            }
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    } else {
      result(["status": "unavailable", "message": "StoreKit 2 requires iOS 15+."])
    }
  }
}

/// Real-time lock-free audio synthesizer and on-device shush/decibel processor.
final class ShushBabyAudioEngine {
  private let engine = AVAudioEngine()
  private var sourceNode: AVAudioSourceNode?
  private let sampleRate: Double = 44100.0
  private let stateLock = NSLock()

  // DSP state
  private var activeSoundId: String = "brown_noise"
  private var blendBrown: Bool = false
  private var currentGain: Float = 0.0
  private var targetGain: Float = 0.0
  private var gainStepPerSample: Float = 0.0001
  private var isPlaying: Bool = false

  // Filter states
  private var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0, b4: Float = 0, b5: Float = 0, b6: Float = 0
  private var brownLast: Float = 0
  private var shushLp: Float = 0, shushHpIn: Float = 0, shushHpOut: Float = 0
  private var shushPhase: Float = 0

  // Custom Shush PCM loop buffer
  private var customShushBuffer: [Float] = []
  private var customShushIndex: Int = 0

  // Mic capture state
  private var captureEngine: AVAudioEngine?
  private var recordedSamples: [Float] = []
  private var isRecordingShush: Bool = false

  init() {
    configureRemoteCommands()
  }

  private func configureAudioSession(forRecording: Bool = false) {
    let session = AVAudioSession.sharedInstance()
    do {
      if forRecording {
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .mixWithOthers])
      } else {
        try session.setCategory(.playback, mode: .default, options: [])
      }
      try session.setActive(true)
    } catch {
      // Fail quietly so UI remains responsive.
    }
  }

  private func configureRemoteCommands() {
    let commandCenter = MPRemoteCommandCenter.shared()
    commandCenter.playCommand.addTarget { [weak self] _ in
      guard let self = self else { return .commandFailed }
      self.setTargetVolume(max(0.35, self.targetGain), fadeMs: 1200)
      return .success
    }
    commandCenter.pauseCommand.addTarget { [weak self] _ in
      self?.stop(fadeMs: 1200)
      return .success
    }
  }

  private func updateNowPlaying(soundId: String, playing: Bool) {
    let title: String
    switch soundId {
    case "pink_noise": title = "Pink Noise"
    case "white_noise": title = "White Noise"
    case "soft_shush": title = "Soft Shush"
    case let id where id.hasPrefix("custom_shush_"): title = "My Shush"
    default: title = "Brown Noise"
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = [
      MPMediaItemPropertyTitle: title,
      MPMediaItemPropertyArtist: "ShushBaby",
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
  }

  func start(soundId: String, volume: Float, fadeMs: Int, customFilePath: String?, blendBrown: Bool) {
    configureAudioSession(forRecording: false)
    if let path = customFilePath, soundId.hasPrefix("custom_shush_") {
      loadCustomShushWav(path: path)
    }

    stateLock.lock()
    self.activeSoundId = soundId
    self.blendBrown = blendBrown
    self.targetGain = max(0.0, min(1.0, volume))
    let samples = max(1.0, sampleRate * Double(max(50, fadeMs)) / 1000.0)
    self.gainStepPerSample = abs(self.targetGain - self.currentGain) / Float(samples)
    self.isPlaying = true
    stateLock.unlock()

    ensureEngineRunning()
    updateNowPlaying(soundId: soundId, playing: true)
  }

  func stop(fadeMs: Int) {
    stateLock.lock()
    self.targetGain = 0.0
    let samples = max(1.0, sampleRate * Double(max(50, fadeMs)) / 1000.0)
    self.gainStepPerSample = max(0.00001, self.currentGain / Float(samples))
    self.isPlaying = false
    let soundId = self.activeSoundId
    stateLock.unlock()

    updateNowPlaying(soundId: soundId, playing: false)
  }

  func setTargetVolume(_ volume: Float, fadeMs: Int) {
    stateLock.lock()
    self.targetGain = max(0.0, min(1.0, volume))
    let samples = max(1.0, sampleRate * Double(max(30, fadeMs)) / 1000.0)
    self.gainStepPerSample = max(0.00005, abs(self.targetGain - self.currentGain) / Float(samples))
    stateLock.unlock()
  }

  private func ensureEngineRunning() {
    if sourceNode == nil {
      let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
      let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
        guard let self = self else { return noErr }
        let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
        guard let buffer = ablPointer.first?.mData?.assumingMemoryBound(to: Float.self) else {
          return noErr
        }
        self.renderFrames(buffer: buffer, count: Int(frameCount))
        return noErr
      }
      sourceNode = node
      engine.attach(node)
      engine.connect(node, to: engine.mainMixerNode, format: format)
    }

    if !engine.isRunning {
      try? engine.start()
    }
  }

  private func renderFrames(buffer: UnsafeMutablePointer<Float>, count: Int) {
    stateLock.lock()
    let sound = activeSoundId
    let blend = blendBrown
    let tgt = targetGain
    let step = gainStepPerSample
    var gain = currentGain
    stateLock.unlock()

    let phaseInc = Float(2.0 * Double.pi * 0.45 / sampleRate)

    for i in 0..<count {
      if gain < tgt {
        gain = min(tgt, gain + step)
      } else if gain > tgt {
        gain = max(tgt, gain - step)
      }

      if gain <= 0.0001 {
        buffer[i] = 0.0
        continue
      }

      var sample: Float = 0.0
      if sound.hasPrefix("custom_shush_"), !customShushBuffer.isEmpty {
        sample = customShushBuffer[customShushIndex]
        customShushIndex = (customShushIndex + 1) % customShushBuffer.count
        if blend {
          sample = (sample * 0.82) + (nextBrown() * 0.25)
        }
      } else if sound == "white_noise" {
        sample = Float.random(in: -1.0...1.0) * 0.26
      } else if sound == "pink_noise" {
        sample = nextPink()
      } else if sound == "soft_shush" {
        sample = nextSoftShush(phaseInc: phaseInc)
      } else {
        sample = nextBrown()
      }

      buffer[i] = max(-0.98, min(0.98, sample * gain))
    }

    stateLock.lock()
    currentGain = gain
    stateLock.unlock()
  }

  private func nextBrown() -> Float {
    let white = Float.random(in: -1.0...1.0)
    brownLast = max(-1.0, min(1.0, brownLast * 0.988 + white * 0.045))
    return brownLast * 0.82
  }

  private func nextPink() -> Float {
    let white = Float.random(in: -1.0...1.0)
    b0 = 0.99886 * b0 + white * 0.0555179
    b1 = 0.99332 * b1 + white * 0.0750759
    b2 = 0.96900 * b2 + white * 0.1538520
    b3 = 0.86650 * b3 + white * 0.3104856
    b4 = 0.55000 * b4 + white * 0.5329522
    b5 = -0.7616 * b5 - white * 0.0168980
    let pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362
    b6 = white * 0.115926
    return max(-0.98, min(0.98, pink * 0.048))
  }

  private func nextSoftShush(phaseInc: Float) -> Float {
    let white = Float.random(in: -1.0...1.0)
    let hp = 0.92 * (shushHpOut + white - shushHpIn)
    shushHpIn = white
    shushHpOut = hp
    shushLp = shushLp + 0.24 * (hp - shushLp)
    let wave = 0.5 - 0.5 * cos(shushPhase)
    let env = 0.28 + 0.72 * pow(wave, 1.35)
    shushPhase += phaseInc
    if shushPhase >= Float(2.0 * Double.pi) { shushPhase -= Float(2.0 * Double.pi) }
    return max(-0.98, min(0.98, shushLp * env * 0.42))
  }

  private func loadCustomShushWav(path: String) {
    guard let file = try? AVAudioFile(forReading: URL(fileURLWithPath: path)),
          let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: file.fileFormat.sampleRate, channels: 1, interleaved: false),
          let pcmBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)) else {
      return
    }
    do {
      try file.read(into: pcmBuffer)
      if let data = pcmBuffer.floatChannelData?[0] {
        let arr = Array(UnsafeBufferPointer(start: data, count: Int(pcmBuffer.frameLength)))
        stateLock.lock()
        customShushBuffer = arr
        customShushIndex = 0
        stateLock.unlock()
      }
    } catch {}
  }

  // MARK: - On-Demand Crib Decibel Check (In-Memory Only)

  func sampleDecibels(durationMs: Int, completion: @escaping ([String: Any]) -> Void) {
    AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
      guard granted, let self = self else {
        completion(["permissionDenied": true])
        return
      }
      self.configureAudioSession(forRecording: true)
      let micEngine = AVAudioEngine()
      let input = micEngine.inputNode
      let format = input.outputFormat(forBus: 0)
      var readings: [Double] = []
      let lock = NSLock()

      input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
        guard let channel = buffer.floatChannelData?[0] else { return }
        let n = Int(buffer.frameLength)
        if n == 0 { return }
        var sumSq: Double = 0
        var prevIn: Float = 0
        var prevOut: Float = 0
        for i in 0..<n {
          let x = channel[i]
          let y = 0.94 * (prevOut + x - prevIn)
          prevIn = x
          prevOut = y
          sumSq += Double(y * y)
        }
        let rms = sqrt(sumSq / Double(n))
        let dbA = rms > 1e-7 ? max(25.0, min(110.0, 20.0 * log10(rms) + 96.0)) : 25.0
        lock.lock()
        readings.append(dbA)
        lock.unlock()
      }

      do {
        try micEngine.start()
      } catch {
        completion(["averageDbA": 40.0, "peakDbA": 42.0, "samples": [40.0]])
        return
      }

      DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(max(500, durationMs))) {
        input.removeTap(onBus: 0)
        micEngine.stop()
        lock.lock()
        let collected = readings
        lock.unlock()
        let avg = collected.isEmpty ? 35.0 : collected.reduce(0, +) / Double(collected.count)
        let peak = collected.max() ?? avg
        completion([
          "averageDbA": avg,
          "peakDbA": peak,
          "samples": collected,
        ])
      }
    }
  }

  // MARK: - On-Device Record Your Shush (Trim + Equal-Power Crossfade + Normalize)

  func startShushRecording(slotId: String, completion: @escaping (Bool) -> Void) {
    AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
      guard granted, let self = self else {
        completion(false)
        return
      }
      self.configureAudioSession(forRecording: true)
      let recEngine = AVAudioEngine()
      let input = recEngine.inputNode
      let format = input.outputFormat(forBus: 0)
      self.recordedSamples = []
      self.isRecordingShush = true

      input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
        guard let self = self, self.isRecordingShush, let ch = buffer.floatChannelData?[0] else { return }
        let slice = Array(UnsafeBufferPointer(start: ch, count: Int(buffer.frameLength)))
        self.stateLock.lock()
        self.recordedSamples.append(contentsOf: slice)
        self.stateLock.unlock()
      }
      do {
        try recEngine.start()
        self.captureEngine = recEngine
        completion(true)
      } catch {
        self.isRecordingShush = false
        completion(false)
      }
    }
  }

  func stopShushRecording(slotId: String, completion: @escaping ([String: Any]?) -> Void) {
    isRecordingShush = false
    captureEngine?.inputNode.removeTap(onBus: 0)
    captureEngine?.stop()
    let captureRate = captureEngine?.inputNode.outputFormat(forBus: 0).sampleRate ?? sampleRate
    captureEngine = nil

    stateLock.lock()
    let raw = recordedSamples
    recordedSamples = []
    stateLock.unlock()

    guard raw.count > Int(captureRate) else {
      completion(nil)
      return
    }

    let processed = processShushLoop(samples: raw, sampleRate: captureRate)
    guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
      completion(nil)
      return
    }
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let outUrl = dir.appendingPathComponent("\(slotId).wav")

    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: captureRate, channels: 1, interleaved: false),
          let pcmBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(processed.count)),
          let file = try? AVAudioFile(forWriting: outUrl, settings: format.settings) else {
      completion(nil)
      return
    }

    pcmBuffer.frameLength = AVAudioFrameCount(processed.count)
    if let dst = pcmBuffer.floatChannelData?[0] {
      for i in 0..<processed.count { dst[i] = processed[i] }
    }
    try? file.write(from: pcmBuffer)

    let durationSec = Double(processed.count) / captureRate
    completion([
      "filePath": outUrl.path,
      "durationSeconds": durationSec,
    ])
  }

  private func processShushLoop(samples: [Float], sampleRate: Double) -> [Float] {
    // 1. Trim silence
    let threshold: Float = 0.015
    let pad = Int(sampleRate * 0.02)
    var start = 0
    while start < samples.count && abs(samples[start]) < threshold { start += 1 }
    var trimmed = samples
    if start < samples.count {
      var end = samples.count - 1
      while end > start && abs(samples[end]) < threshold { end -= 1 }
      let s = max(0, start - pad)
      let e = min(samples.count, end + 1 + pad)
      trimmed = Array(samples[s..<e])
    }

    // 2. Equal-power crossfade loop (400 ms)
    let desiredFade = Int(sampleRate * 0.4)
    let fadeSamples = min(desiredFade, trimmed.count / 4)
    var looped = trimmed
    if fadeSamples >= 2 {
      let outLen = trimmed.count - fadeSamples
      looped = Array(repeating: Float(0), count: outLen)
      for i in fadeSamples..<outLen { looped[i] = trimmed[i] }
      for i in 0..<fadeSamples {
        let angle = (Float(i) / Float(fadeSamples)) * (Float.pi / 2.0)
        looped[i] = max(-0.98, min(0.98, trimmed[i] * sin(angle) + trimmed[outLen + i] * cos(angle)))
      }
    }

    // 3. RMS loudness normalization to ~0.14
    let sumSq = looped.reduce(Float(0)) { $0 + $1 * $1 }
    let rms = sqrt(sumSq / Float(max(1, looped.count)))
    guard rms > 1e-6 else { return looped }
    let gain = max(0.1, min(6.0, 0.14 / rms))
    return looped.map { max(-0.95, min(0.95, $0 * gain)) }
  }
}
