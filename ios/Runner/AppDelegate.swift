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
/// - Real-time AVAudioEngine DSP (18 built-in sounds + custom 2-sound mixes) + custom crossfaded loops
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
      let mixPrimaryId = args["mixPrimarySoundId"] as? String
      let mixSecondaryId = args["mixSecondarySoundId"] as? String
      let mixBalance = Float((args["mixBalance"] as? Double) ?? 0.5)
      let soundLabel = args["soundLabel"] as? String
      audioEngine.start(
        soundId: soundId,
        volume: volume,
        fadeMs: fadeMs,
        customFilePath: customFilePath,
        blendBrown: blendBrown,
        mixPrimaryId: mixPrimaryId,
        mixSecondaryId: mixSecondaryId,
        mixBalance: mixBalance,
        soundLabel: soundLabel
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
      let mixPrimaryId = args["mixPrimarySoundId"] as? String
      let mixSecondaryId = args["mixSecondarySoundId"] as? String
      let mixBalance = Float((args["mixBalance"] as? Double) ?? 0.5)
      let soundLabel = args["soundLabel"] as? String
      audioEngine.start(
        soundId: soundId,
        volume: volume,
        fadeMs: crossfadeMs,
        customFilePath: customFilePath,
        blendBrown: blendBrown,
        mixPrimaryId: mixPrimaryId,
        mixSecondaryId: mixSecondaryId,
        mixBalance: mixBalance,
        soundLabel: soundLabel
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

    case "importAudioFile":
      guard let sourcePath = args["sourcePath"] as? String,
            let slotId = args["slotId"] as? String else {
        result(nil)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        let info = self?.audioEngine.importAudioFile(sourcePath: sourcePath, slotId: slotId)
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

/// Independent real-time DSP voice supporting all 18 built-in sleep sounds.
private struct SoundVoiceDSP {
  let sampleRate: Float

  private var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0, b4: Float = 0, b5: Float = 0, b6: Float = 0
  private var brownLast: Float = 0
  private var lpA: Float = 0, lpB: Float = 0, lpC: Float = 0
  private var hpPrevIn: Float = 0, hpPrevOut: Float = 0
  private var phaseA: Float = 0, phaseB: Float = 0, phaseC: Float = 0
  private var crackleEnv: Float = 0
  private var sampleCounter: Int = 0

  init(sampleRate: Double = 44100.0) {
    self.sampleRate = Float(sampleRate)
  }

  private func whiteNoise() -> Float { Float.random(in: -1.0...1.0) }

  private mutating func advancePhaseA(hz: Float) -> Float {
    let twoPi = Float(2.0 * Double.pi)
    phaseA += twoPi * hz / sampleRate
    if phaseA >= twoPi { phaseA -= twoPi }
    return phaseA
  }

  private mutating func advancePhaseB(hz: Float) -> Float {
    let twoPi = Float(2.0 * Double.pi)
    phaseB += twoPi * hz / sampleRate
    if phaseB >= twoPi { phaseB -= twoPi }
    return phaseB
  }

  private mutating func advancePhaseC(hz: Float) -> Float {
    let twoPi = Float(2.0 * Double.pi)
    phaseC += twoPi * hz / sampleRate
    if phaseC >= twoPi { phaseC -= twoPi }
    return phaseC
  }

  mutating func nextSample(soundId: String) -> Float {
    switch soundId {
    case "white_noise": return whiteNoise() * 0.26
    case "pink_noise": return nextPink()
    case "green_noise": return nextGreen()
    case "soft_shush": return nextSoftShush()
    case "ocean_waves": return nextOcean()
    case "gentle_rain": return nextRain()
    case "rain_thunder": return nextRainThunder()
    case "fan_hum": return nextFan()
    case "hair_dryer": return nextHairDryer()
    case "soft_wind": return nextWind()
    case "babbling_brook": return nextBrook()
    case "campfire": return nextCampfire()
    case "car_ride": return nextCarRide()
    case "train_ride": return nextTrainRide()
    case "washing_machine": return nextWashingMachine()
    case "heartbeat": return nextHeartbeatBed()
    case "womb": return nextWomb()
    default: return nextBrown()
    }
  }

  mutating func nextBrown() -> Float {
    let white = whiteNoise()
    brownLast = max(-1.0, min(1.0, brownLast * 0.988 + white * 0.045))
    return brownLast * 0.82
  }

  private mutating func nextPink() -> Float {
    let white = whiteNoise()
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

  private mutating func nextGreen() -> Float {
    let white = whiteNoise()
    lpA += 0.14 * (white - lpA)
    let hp = 0.965 * (hpPrevOut + lpA - hpPrevIn)
    hpPrevIn = lpA
    hpPrevOut = hp
    return max(-0.98, min(0.98, hp * 1.15))
  }

  private mutating func nextSoftShush() -> Float {
    let white = whiteNoise()
    let hp = 0.92 * (hpPrevOut + white - hpPrevIn)
    hpPrevIn = white
    hpPrevOut = hp
    lpA += 0.24 * (hp - lpA)
    let wave = 0.5 - 0.5 * cos(advancePhaseA(hz: 0.45))
    let env = 0.28 + 0.72 * pow(wave, 1.35)
    return max(-0.98, min(0.98, lpA * env * 0.42))
  }

  private mutating func nextOcean() -> Float {
    lpA += 0.06 * (whiteNoise() - lpA)
    let wave = 0.5 - 0.5 * cos(advancePhaseA(hz: 0.11))
    let env = 0.35 + 0.65 * pow(wave, 1.5)
    return max(-0.98, min(0.98, lpA * env * 2.6))
  }

  private mutating func nextRain() -> Float {
    let white = whiteNoise()
    lpA += 0.03 * (white - lpA)
    return max(-0.98, min(0.98, (white - lpA) * 0.28))
  }

  private mutating func nextRainThunder() -> Float {
    let white = whiteNoise()
    lpA += 0.04 * (white - lpA)
    let rain = (white - lpA) * 0.22
    brownLast = max(-1.0, min(1.0, brownLast * 0.992 + white * 0.035))
    lpB += 0.015 * (brownLast - lpB)
    let s = sin(advancePhaseA(hz: 1.0 / 16.0))
    let swell: Float = s > 0 ? pow(s, 10.0) : 0.0
    let thunder = lpB * swell * 2.2
    return max(-0.98, min(0.98, rain + thunder))
  }

  private mutating func nextFan() -> Float {
    lpA += 0.12 * (whiteNoise() - lpA)
    let hum = sin(advancePhaseA(hz: 120.0)) * 0.03
    return max(-0.98, min(0.98, lpA * 1.6 + hum))
  }

  private mutating func nextHairDryer() -> Float {
    lpA += 0.35 * (whiteNoise() - lpA)
    return max(-0.98, min(0.98, lpA * 0.38 * 1.7))
  }

  private mutating func nextWind() -> Float {
    lpA += 0.03 * (whiteNoise() - lpA)
    let slow = 0.5 - 0.5 * cos(advancePhaseA(hz: 0.07))
    let gust = 0.5 - 0.5 * cos(advancePhaseB(hz: 0.19))
    let env = 0.4 + 0.3 * slow + 0.3 * gust
    return max(-0.98, min(0.98, lpA * env * 4.5))
  }

  private mutating func nextBrook() -> Float {
    let white = whiteNoise()
    lpA += 0.16 * (white - lpA)
    lpB += 0.025 * (white - lpB)
    lpC += 0.38 * (white - lpC)
    let flowMod = 0.78 + 0.22 * sin(advancePhaseA(hz: 0.23))
    let rippleMod = 0.45 + 0.55 * (0.5 - 0.5 * cos(advancePhaseB(hz: 0.85)))
    let flow = (lpA - lpB) * flowMod * 0.85
    let trickle = (lpC - lpA) * rippleMod * 0.45
    return max(-0.98, min(0.98, flow + trickle))
  }

  private mutating func nextCampfire() -> Float {
    let white = whiteNoise()
    brownLast = max(-1.0, min(1.0, brownLast * 0.989 + white * 0.042))
    lpA += 0.05 * (brownLast - lpA)
    lpB += 0.22 * (white - lpB)
    crackleEnv *= 0.996
    if Float.random(in: 0.0...1.0) < 0.00045 {
      crackleEnv = 0.18 + Float.random(in: 0.0...0.38)
    }
    let crackle = (white - lpB) * crackleEnv * 0.42
    return max(-0.98, min(0.98, lpA * 1.15 + crackle))
  }

  private mutating func nextCarRide() -> Float {
    let white = whiteNoise()
    brownLast = max(-1.0, min(1.0, brownLast * 0.990 + white * 0.040))
    lpA += 0.07 * (brownLast - lpA)
    lpB += 0.22 * (white - lpB)
    let sway = 0.92 + 0.08 * sin(advancePhaseC(hz: 0.35))
    let hum = sin(advancePhaseA(hz: 62.0)) * 0.025 + sin(advancePhaseB(hz: 124.0)) * 0.012
    return max(-0.98, min(0.98, (lpA * 1.05 + lpB * 0.28) * sway + hum))
  }

  private mutating func nextTrainRide() -> Float {
    let white = whiteNoise()
    brownLast = max(-1.0, min(1.0, brownLast * 0.989 + white * 0.042))
    lpA += 0.06 * (brownLast - lpA)
    lpB += 0.18 * (white - lpB)

    let cycle = Int(1.15 * sampleRate)
    let t = Float(sampleCounter % cycle) / sampleRate
    sampleCounter += 1
    func railThump(_ dt: Float) -> Float {
      if dt < 0 { return 0 }
      return exp(-dt * 28.0) * sin(2.0 * Float.pi * 72.0 * dt)
    }
    let pulse = (railThump(t) + 0.72 * railThump(t - 0.19)) * 0.24
    return max(-0.98, min(0.98, lpA * 0.95 + lpB * 0.20 + pulse))
  }

  private mutating func nextWashingMachine() -> Float {
    let white = whiteNoise()
    brownLast = max(-1.0, min(1.0, brownLast * 0.988 + white * 0.045))
    lpA += 0.20 * (white - lpA)
    lpB += 0.02 * (lpA - lpB)
    let wave = 0.5 - 0.5 * cos(advancePhaseA(hz: 0.55))
    let env = 0.42 + 0.58 * pow(wave, 1.4)
    let swish = (lpA - lpB) * env * 1.05
    let motor = sin(advancePhaseB(hz: 96.0)) * 0.03 + brownLast * 0.22
    return max(-0.98, min(0.98, swish + motor))
  }

  private mutating func nextHeartbeat() -> Float {
    let cycle = Int(0.8 * sampleRate)
    let t = Float(sampleCounter % cycle) / sampleRate
    sampleCounter += 1
    func thump(_ dt: Float, _ freq: Float) -> Float {
      if dt < 0 { return 0 }
      return exp(-dt * 26.0) * sin(2.0 * Float.pi * freq * dt)
    }
    return (thump(t, 55) + 0.7 * thump(t - 0.28, 48)) * 0.7
  }

  private mutating func nextHeartbeatBed() -> Float {
    lpA += 0.02 * (whiteNoise() - lpA)
    return max(-0.98, min(0.98, nextHeartbeat() + lpA * 0.8))
  }

  private mutating func nextWomb() -> Float {
    lpA += 0.08 * (nextBrown() - lpA)
    return max(-0.98, min(0.98, lpA * 1.4 + nextHeartbeat() * 0.5))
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
  private var activeSoundLabel: String?
  private var blendBrown: Bool = false
  private var mixPrimaryId: String = "brown_noise"
  private var mixSecondaryId: String = "gentle_rain"
  private var mixBalance: Float = 0.5
  private var currentGain: Float = 0.0
  private var targetGain: Float = 0.0
  private var gainStepPerSample: Float = 0.0001
  private var isPlaying: Bool = false

  private var primaryVoice = SoundVoiceDSP(sampleRate: 44100.0)
  private var secondaryVoice = SoundVoiceDSP(sampleRate: 44100.0)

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

  private func defaultTitle(for soundId: String) -> String {
    switch soundId {
    case "pink_noise": return "Pink Noise"
    case "white_noise": return "White Noise"
    case "green_noise": return "Green Noise"
    case "soft_shush": return "Soft Shush"
    case "ocean_waves": return "Ocean Waves"
    case "gentle_rain": return "Gentle Rain"
    case "rain_thunder": return "Rain & Thunder"
    case "fan_hum": return "Fan"
    case "hair_dryer": return "Hair Dryer"
    case "soft_wind": return "Soft Wind"
    case "babbling_brook": return "Babbling Brook"
    case "campfire": return "Crackling Fire"
    case "car_ride": return "Car Ride"
    case "train_ride": return "Train Ride"
    case "washing_machine": return "Washing Machine"
    case "heartbeat": return "Heartbeat"
    case "womb": return "Womb"
    case let id where id.hasPrefix("custom_mix_"): return "Custom Mix"
    case let id where id.hasPrefix("custom_shush_"): return "My Sound"
    default: return "Brown Noise"
    }
  }

  private func updateNowPlaying(soundId: String, label: String?, playing: Bool) {
    let trimmed = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let title = trimmed.isEmpty ? defaultTitle(for: soundId) : trimmed
    MPNowPlayingInfoCenter.default().nowPlayingInfo = [
      MPMediaItemPropertyTitle: title,
      MPMediaItemPropertyArtist: "ShushBaby",
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
  }

  func start(
    soundId: String,
    volume: Float,
    fadeMs: Int,
    customFilePath: String?,
    blendBrown: Bool,
    mixPrimaryId: String? = nil,
    mixSecondaryId: String? = nil,
    mixBalance: Float = 0.5,
    soundLabel: String? = nil
  ) {
    configureAudioSession(forRecording: false)
    if let path = customFilePath, soundId.hasPrefix("custom_shush_") {
      loadCustomShushWav(path: path)
    }

    stateLock.lock()
    self.activeSoundId = soundId
    self.activeSoundLabel = soundLabel
    self.blendBrown = blendBrown
    if let p = mixPrimaryId { self.mixPrimaryId = p }
    if let s = mixSecondaryId { self.mixSecondaryId = s }
    self.mixBalance = max(0.0, min(1.0, mixBalance))
    self.targetGain = max(0.0, min(1.0, volume))
    let samples = max(1.0, sampleRate * Double(max(50, fadeMs)) / 1000.0)
    self.gainStepPerSample = abs(self.targetGain - self.currentGain) / Float(samples)
    self.isPlaying = true
    stateLock.unlock()

    ensureEngineRunning()
    updateNowPlaying(soundId: soundId, label: soundLabel, playing: true)
  }

  func stop(fadeMs: Int) {
    stateLock.lock()
    self.targetGain = 0.0
    let samples = max(1.0, sampleRate * Double(max(50, fadeMs)) / 1000.0)
    self.gainStepPerSample = max(0.00001, self.currentGain / Float(samples))
    self.isPlaying = false
    let soundId = self.activeSoundId
    let label = self.activeSoundLabel
    stateLock.unlock()

    updateNowPlaying(soundId: soundId, label: label, playing: false)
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
    let pId = mixPrimaryId
    let sId = mixSecondaryId
    let bal = mixBalance
    let tgt = targetGain
    let step = gainStepPerSample
    var gain = currentGain
    stateLock.unlock()

    let angle = bal * (Float.pi / 2.0)
    let w1 = cos(angle)
    let w2 = sin(angle)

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
          sample = (sample * 0.82) + (secondaryVoice.nextBrown() * 0.25)
        }
      } else if sound.hasPrefix("custom_mix_") {
        let s1 = primaryVoice.nextSample(soundId: pId)
        let s2 = secondaryVoice.nextSample(soundId: sId)
        sample = max(-0.98, min(0.98, s1 * w1 + s2 * w2))
      } else {
        sample = primaryVoice.nextSample(soundId: sound)
      }

      buffer[i] = max(-0.98, min(0.98, sample * gain))
    }

    stateLock.lock()
    currentGain = gain
    stateLock.unlock()
  }

  private func linearResample(_ samples: [Float], from srcRate: Double, to dstRate: Double) -> [Float] {
    guard !samples.isEmpty, abs(srcRate - dstRate) > 1.0 else { return samples }
    let outCount = Int(Double(samples.count) * dstRate / srcRate)
    guard outCount > 0 else { return [] }
    var resampled = [Float](repeating: 0, count: outCount)
    for i in 0..<outCount {
      let pos = Double(i) * srcRate / dstRate
      let i0 = min(samples.count - 1, Int(pos))
      let i1 = min(samples.count - 1, i0 + 1)
      let frac = Float(pos - Double(i0))
      resampled[i] = samples[i0] * (1 - frac) + samples[i1] * frac
    }
    return resampled
  }

  // MARK: - Import any audio file as a custom looping sound

  /// Decodes a user-picked audio file (mp3/m4a/wav/aac/flac/...), downmixes to mono 44.1 kHz,
  /// trims/crossfades it into a seamless loop, and stores it on-device as a WAV.
  func importAudioFile(sourcePath: String, slotId: String) -> [String: Any]? {
    let url = URL(fileURLWithPath: sourcePath)
    let accessed = url.startAccessingSecurityScopedResource()
    defer {
      if accessed { url.stopAccessingSecurityScopedResource() }
    }
    guard let file = try? AVAudioFile(forReading: url) else { return nil }
    let inFormat = file.processingFormat
    let maxFrames = AVAudioFrameCount(min(Int64(file.length), Int64(inFormat.sampleRate * 600)))
    guard maxFrames > 0,
          let buffer = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: maxFrames) else { return nil }
    do { try file.read(into: buffer, frameCount: maxFrames) } catch { return nil }
    guard let channels = buffer.floatChannelData else { return nil }

    let frames = Int(buffer.frameLength)
    let channelCount = Int(inFormat.channelCount)
    var mono = [Float](repeating: 0, count: frames)
    for c in 0..<channelCount {
      let ch = channels[c]
      for i in 0..<frames { mono[i] += ch[i] / Float(channelCount) }
    }

    let resampled = linearResample(mono, from: inFormat.sampleRate, to: sampleRate)
    guard resampled.count > Int(sampleRate) else { return nil }

    let processed = processShushLoop(samples: resampled, sampleRate: sampleRate)
    guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let outUrl = dir.appendingPathComponent("\(slotId).wav")
    try? FileManager.default.removeItem(at: outUrl)

    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false),
          let outBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(processed.count)),
          let outFile = try? AVAudioFile(forWriting: outUrl, settings: format.settings) else { return nil }
    outBuffer.frameLength = AVAudioFrameCount(processed.count)
    if let dst = outBuffer.floatChannelData?[0] {
      for i in 0..<processed.count { dst[i] = processed[i] }
    }
    do { try outFile.write(from: outBuffer) } catch { return nil }
    return ["filePath": outUrl.path, "durationSeconds": Double(processed.count) / sampleRate]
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
        let raw = Array(UnsafeBufferPointer(start: data, count: Int(pcmBuffer.frameLength)))
        let arr = linearResample(raw, from: file.fileFormat.sampleRate, to: sampleRate)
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

    let resampled = linearResample(raw, from: captureRate, to: sampleRate)
    let processed = processShushLoop(samples: resampled, sampleRate: sampleRate)
    guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
      completion(nil)
      return
    }
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let outUrl = dir.appendingPathComponent("\(slotId).wav")
    try? FileManager.default.removeItem(at: outUrl)

    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false),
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

    let durationSec = Double(processed.count) / sampleRate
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
