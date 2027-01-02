# ShushBaby

**Minimalist zero-glare red nightlight, real-time white noise, custom shush looper, and built-in crib decibel check for new parents (iOS & Android).**

> **100% Free + Optional Tip Jar** · Zero ads · Zero subscriptions · Zero accounts · Works 100% offline in Airplane Mode.

---

## Key Features (v1.0 MVP)

- **Zero-Glare Cold Start & Full-Screen Gesture Canvas**
  - Launches directly into ultra-dark red (`#120000`) on both iOS and Android — zero blinding white splash screens.
  - **Swipe up/down anywhere:** smooth perceptual brightness dimming (including OLED blackout).
  - **Swipe left/right anywhere:** volume adjustment with subtle haptic ticks.
  - **Double-tap anywhere:** toggle sound play/pause with a smooth 1.8s fade.
  - **Controls:** dim controls stay visible while unlocked; Lock hides them for a clean colour canvas.
- **3 One-Tap Context Night Modes** *(long-press a mode, or use "Save these settings to a Night Mode" in the sound sheet, to save light, sound, volume, timer, dim/fade and vibration defaults; Undo available)*
  - **Feed:** Warm Amber at 15% + low Pink Noise + large ultra-dim elapsed feed timer (`MM:SS`, tap to reset).
  - **Diaper:** Deep Red at 45% + Soft Shush (auto-dims smoothly to 10% after 5 minutes).
  - **Sleep:** Fades display smoothly to OLED Blackout over 30s while Brown Noise plays continuously.
- **Real-Time Synthesized Sound Engine (Zero Loop Seams)**
  - Mathematically generated **Brown Noise**, **Pink Noise**, **White Noise**, and **Soft Shush** via native `AVAudioEngine` (iOS) and `AudioTrack` Foreground Service (Android) — works screen-off and in Airplane Mode with a 5-minute gradual sleep timer fade-out.
- **Custom "Record Your Shush" Looper (100% On-Device)**
  - Up to 3 local slots (*Mom Shush*, *Dad Shush*, *Gentle Hum*).
  - Hold to record 3–10 seconds → automatic silence trimming, 400 ms equal-power cosine/sine crossfade looping, RMS loudness normalization, optional faint Brown Noise underlay, and one-tap delete.
- **Built-In Crib Decibel Check (Safe Volume Guard)**
  - On-demand 3-second local microphone sampling (strictly in memory, never saved or uploaded) with pediatric safe-listening zones (`≤ 50 dB` Safe, `51–60 dB` Caution, `> 60 dB` Too Loud) and a one-tap **Safe Volume Cap**.
- **Accidental-Touch Lock**
  - One-tap screen lock blocks stray swipes; press and hold anywhere for 2 seconds to unlock.

---

## Architecture

- `lib/dsp/` — Pure-Dart real-time DSP algorithms (`NoiseSynthesizer`, `ShushLoopProcessor`, `DecibelEstimator`) mirrored by native engines and thoroughly unit-tested.
- `lib/models/` — Immutable domain models for light presets, sound profiles, Night Modes, sleep timers, decibel readings, shush slots, and tip tiers.
- `lib/services/` — Thin `MethodChannel` bridges (`com.shushbaby/audio`, `device`, `decibel`, `tip_jar`) + local-only JSON storage.
- `lib/state/` — `ShushBabyController` orchestrating light, audio, timers, modes, lock, safe cap, and local persistence.
- `lib/ui/` — Strict zero-glare dark-red / OLED true-black UI canvas and dim bottom sheets.
- `ios/Runner/AppDelegate.swift` — Native `AVAudioEngine` real-time DSP, crossfade Shush capture, mic dBA sampler, `MPNowPlayingInfoCenter`, `UIScreen` brightness/wake lock, and StoreKit 2 Tip Jar.
- `android/app/src/main/kotlin/com/shushbaby/shushbaby/` — Native `ShushBabyAudioService` (`FOREGROUND_SERVICE_MEDIA_PLAYBACK` + `AudioTrack` DSP), `ShushBabyMicRecorder` (`AudioRecord` dBA + Shush WAV processor), and `MainActivity` bridges.
- `docs/PRD.md` — Full Product Requirements Document.

---

## Getting Started

```bash
# Install dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run unit & widget tests
flutter test

# Run on connected iOS or Android device
flutter run
```

### Store Setup (Optional Tip Jar)
Configure three consumable In-App Purchase product IDs in App Store Connect and Google Play Console:
- `shushbaby_tip_espresso` (\$1.99)
- `shushbaby_tip_latte` (\$4.99)
- `shushbaby_tip_sleep` (\$9.99)
