# Product Requirements Document: Minimalist Baby Nightlight & White Noise App

> [!NOTE]
> **Working Name:** *ShushBaby* (placeholder)  
> **Platforms:** iOS & Android (Cross-Platform)  
> **Target Audience:** Parents and caregivers of newborns and infants (0–18 months)  
> **Core Promise:** No ads. No subscriptions. No accounts. Zero bright flashes at 3 a.m. Works 100% offline.

---

## 1. Problem & Value Proposition

### The Problem
Existing baby white noise and nightlight apps suffer from four recurring 3 a.m. failures:
1. **Blinding UI:** White splash screens, bright settings menus, and tiny buttons wake both parent and baby.
2. **Dark-pattern monetization:** Pop-up video ads, sudden audio interruptions, and \$5–\$10/week subscription traps.
3. **Jarring audio:** Short looping clips with audible clicks/gaps, abrupt timer cutoffs, and no guidance on safe infant volume levels.
4. **Over-complexity:** Bloated trackers, social feeds, and login walls when a parent just needs dim red light and soothing sound with one thumb.

### Value Proposition
A single-screen, gesture-first nightlight and real-time sound machine designed for eyes-half-closed, one-handed use—differentiated by **one-tap Night Modes**, **seamless synthesized audio**, and a **built-in Crib Decibel Check**.

---

## 2. Target Users & Core Scenarios

| Scenario | Time / Context | User Need |
| :--- | :--- | :--- |
| **Midnight Diaper Change** | 2:30 a.m., pitch-black nursery, one hand holding baby | Instant deep-red light bright enough to see wipes/snaps without triggering wakefulness, plus soft shushing that auto-dims afterward. |
| **Night Feed** | 3:15 a.m., rocking chair | Ultra-dim amber glow + unobtrusive elapsed timer to track how long the feed has been going + quiet pink noise. |
| **Crib Transfer & Sleep** | 3:45 a.m., placing drowsy baby down | Screen fades completely to black over 30 seconds while continuous brown noise keeps running safely in Airplane Mode. |
| **First-Time Volume Setup** | Bedtime setup | Reassurance that white noise volume at the crib mattress is within pediatrician-recommended safe limits (~50 dB). |

---

## 3. Scope: MVP vs. Phase 2

### In Scope (MVP — v1.0)
- Zero-glare full-screen nightlight (Deep Red, Warm Amber, Soft Candle, Blackout)
- Eyes-closed full-screen gesture controls (brightness, volume, play/pause, lock)
- 3 one-tap **Night Modes** (*Feed*, *Diaper*, *Sleep*) with customizable defaults
- Real-time synthesized audio engine (White, Pink, Brown noise + Soft Shush) with smooth fade-in/fade-out
- **"Record Your Shush"** custom parent voice/shush recorder with seamless crossfade looping (100% on-device)
- **Crib Decibel Check** using on-device microphone with visual safe/caution/loud indicator
- Full background audio, screen-off playback, and Airplane Mode support
- Zero accounts, zero ads, zero analytics/tracking

### Out of Scope for MVP (Phase 2+)
- **Spare-Phone Remote Control** (local Wi-Fi / Bluetooth pairing between nursery device and parent's phone)
- **Local On-Device Cry Detection** (auto-fades sound back up if baby stirs)
- **Apple Watch / Wear OS companion** for wrist dimming and timer glance
- **Feed/Diaper history log** (keep MVP strictly focused on light + sound)

---

## 4. User Flow & Screen Architecture

The entire app centers on **one primary full-screen canvas**. Secondary tools (Mode Bar, Decibel Check, Shush Recorder, Settings Drawer) appear as ultra-dim dark-red overlays that stay visible while unlocked and are hidden only when the screen is locked.

```mermaid
flowchart TD
    Launch["App Launch (Instant Deep-Red Canvas, No Splash)"] --> Main["Primary Gesture Canvas"]
    Main -->|"Swipe Up / Down"| Bright["Adjust Brightness (0% - 100%)"]
    Main -->|"Swipe Left / Right"| Vol["Adjust Volume (Soft HUD Pill)"]
    Main -->|"Double Tap"| Audio["Toggle Sound (2s Smooth Fade)"]
    Main -->|"Single Tap"| Overlay["Show Dim Controls (Auto-Hide 5s)"]
    Overlay --> Modes["Select Night Mode (Feed / Diaper / Sleep)"]
    Overlay --> Sound["Switch Sound & Auto-Fade Timer"]
    Overlay --> Shush["Record Your Shush (3-10s Crossfade Loop)"]
    Overlay --> Lock["Touch Lock (Hold 2s to Unlock)"]
    Overlay --> Decibel["Crib Decibel Check (3s Mic Sample)"]
    Decibel -->|"Apply Recommended Cap"| Main
```

---

## 5. Functional Requirements

### FR-1: Zero-Glare Full-Screen Nightlight & Gesture Controls
- **Cold start:** App MUST launch directly into the last-used dim color (default: Deep Red at 20% brightness) with **no white splash screen**, no modal pop-ups, and no onboarding carousel after first launch.
- **Color presets:**
  - Deep Red (`#8B0000` to `#FF1A1A` scaled by brightness)
  - Warm Amber (`#CC5500` scaled)
  - Soft Candle (`#FF9933` scaled, optional subtle breathing pulse)
  - Screen Off / Blackout (`#000000` OLED true black)
- **Full-screen gestures:**
  - **Vertical drag anywhere:** Smoothly adjusts screen brightness (including system screen brightness down to hardware minimum, plus an additional black alpha overlay for sub-minimum dimming).
  - **Horizontal drag anywhere:** Smoothly adjusts app audio volume with subtle haptic ticks at 10% increments.
  - **Double tap anywhere:** Toggles audio play/pause with a smooth 2-second fade-in/fade-out.
  - **Controls:** Minimal, low-contrast red controls stay visible whenever the screen is unlocked. They are hidden only while the screen is locked (FR-6), leaving a clean color canvas.
- **Smart exit dimming:** Restores the user's original system brightness smoothly when leaving the app (with an option to keep minimum brightness at night).

### FR-2: One-Tap Context "Night Modes"
Three large, thumb-friendly preset pills shown at the bottom of the dim overlay:

| Mode | Default Light | Default Sound | Default Behavior |
| :--- | :--- | :--- | :--- |
| **Feed** | Warm Amber, 15% brightness | Pink Noise, low volume | Displays a large, ultra-dim elapsed feed timer (`MM:SS`) readable across the room; tap timer to reset. |
| **Diaper** | Deep Red, 45% brightness | Soft Shush | Auto-dims smoothly back to 10% after 5 minutes if untouched. |
| **Sleep** | Fades to Blackout over 30s | Brown Noise | Continues audio indefinitely or follows selected sleep fade timer (30m / 1h / 2h / All Night). |

- Users can long-press any Mode pill to save the current brightness, color, sound, and timer as that mode's new default.

### FR-3: Real-Time Synthesized Sound Engine
- **Built-in sound profiles (MVP):**
  1. **Brown Noise** (deepest, warmest rumble — default for sleep)
  2. **Pink Noise** (balanced, softer than white noise)
  3. **White Noise** (classic steady static)
  4. **Soft Shush** (rhythmic, low-pass filtered shushing)
- **Seamless audio:** Noise profiles MUST be mathematically synthesized in real time via native audio DSP (e.g., Web Audio / AVAudioEngine / Oboe) so there are **zero loop seams, clicks, or gaps**, minimal app size (<15 MB), and 100% offline playback.
- **Smooth transitions:**
  - Play/Pause: 1.5–2.0 second exponential fade.
  - Sound switching: 1.5 second crossfade.
  - Sleep timer end: 5-minute gradual fade-out (never an abrupt stop).
- **Audio interruption handling:** Gracefully duck/pause on phone calls and automatically resume with a gentle fade-in afterward; ignore short notification chimes where OS permits.

### FR-4: Built-In Crib Decibel Check (Safe Volume Guard)
- **User flow:**
  1. Parent opens **Safe Volume Check** from the dim overlay.
  2. App instructs: *"Start your sound where the phone will sit, or hold your phone near the crib mattress for 3 seconds."*
  3. App requests microphone permission **only when tapped** (never on first launch).
  4. Measures 3-second A-weighted approximate dB level (dBA) locally on-device.
- **Result feedback (dim red/amber safe palette — no glaring bright green/white):**
  - **Safe (≤ 50 dB):** *"Good level for sleep."*
  - **Caution (51–60 dB):** *"A bit loud — consider lowering volume or moving the device farther from the crib."*
  - **Too Loud (> 60 dB):** *"Too loud for baby's ears"* + one-tap **"Lower to Safe Level"** button.
- **Optional Safe Volume Cap:** Toggle in settings to limit max app output volume based on calibration.
- **Disclaimer:** Clearly state that phone microphones are approximate (not a calibrated medical SPL meter) and cite standard safe-sleep placement guidance (place device across the room, never inside the crib).

### FR-5: Background, Screen-Off & Airplane Mode Operation
- Audio MUST continue uninterrupted when:
  - The screen locks or turns off.
  - The user switches to another app.
  - The device is in **Airplane Mode** (zero network requests required).
- Provide lock-screen / notification media controls (Play/Pause, Current Sound) so parents can pause without unlocking.
- Screen wake-lock option while Nightlight is active (keeps display awake until Blackout/Sleep timer completes).

### FR-6: Accidental-Touch Lock ("Pocket / Crib Lock")
- One-tap **Lock** icon disables brightness/volume swipes and mode switches so brushing the screen doesn't blast light or sound.
- **Unlock:** Press and hold anywhere for 2 seconds (with a dim circular progress ring around the thumb).

### FR-7: Custom "Record Your Shush" Looper
- **One-thumb capture:** Inside the dim sound picker, parents tap **My Shush → Hold to Record** to record **3 to 10 seconds** of their own voice (*"shhhhh"*, gentle humming, or rhythmic patting).
- **Automatic seamless loop processing (on-device):**
  - Trims leading/trailing dead silence automatically.
  - Applies a smooth overlap **crossfade** (e.g., 300–500 ms equal-power crossfade) so the recording loops continuously with **zero clicks, pops, or abrupt breath cutoffs**.
  - Normalizes output loudness so it matches the built-in noise profiles (no sudden volume jump when switching sounds).
- **Playback & Night Modes:** Appears directly alongside *Brown / Pink / White / Soft Shush* and can be saved as the default sound for any Night Mode (e.g., *Diaper* or *Sleep*) and blended optionally with faint brown noise underneath.
- **Management & Privacy:** Stored strictly in local app storage (never synced or uploaded); supports up to 3 saved slots (e.g., *Mom*, *Dad*, *Hum*) with one-tap re-record or delete.

---

## 6. Non-Functional Requirements

| Category | Requirement |
| :--- | :--- |
| **Launch Speed** | Cold start to interactive dim canvas in **< 500 ms**. |
| **Battery Efficiency** | Overnight 8-hour audio-only (screen off) playback consumes **< 10% battery** on a modern smartphone; OLED true-black background used wherever possible. |
| **Privacy & Trust** | **Zero** user accounts, **zero** cloud transmission, **zero** third-party ad/analytics SDKs. Microphone audio for Decibel Check is processed strictly in memory; custom "Record Your Shush" clips stay strictly on-device and are deletable with one tap. |
| **Offline-First** | 100% of features work with no Wi-Fi or cellular data. |
| **Accessibility** | Large touch targets (≥ 48×48 dp), VoiceOver / TalkBack labels on all controls, haptic confirmation for blind/dark interaction. |
| **App Size** | Target **< 15 MB** install size (enabled by real-time audio synthesis instead of large MP3 bundles). |

---

## 7. Cross-Platform Architecture & OS Requirements (iOS & Android)

### Recommended Stack Options
| Framework | Pros | Native Bridge Needed |
| :--- | :--- | :--- |
| **Flutter (Recommended)** | Smooth 60/120 fps gesture canvas, fast cold start, consistent dark-red rendering across iOS & Android, easy OLED true-black UI. | Thin platform channel for real-time audio synthesis (or `flutter_soloud` / native DSP) + mic dBA/shush capture. |
| **React Native (Expo with Prebuild)** | Great if you already know TypeScript/React; strong ecosystem for brightness, haptics, and IAP. | Custom native module (Swift + Kotlin) for zero-seam real-time DSP synthesis, crossfade looper, and background audio reliability. |

### Platform-Specific OS Requirements
| Requirement | iOS Implementation | Android Implementation |
| :--- | :--- | :--- |
| **Zero-Glare Cold Start** | Solid dark-red/black `LaunchScreen.storyboard` (never white). | Dark `SplashScreen` API theme with `#000000` / deep-red window background. |
| **Background & Screen-Off Audio** | `AVAudioSession` category `.playback`, `UIBackgroundModes: audio`, `MPNowPlayingInfoCenter` lock-screen controls. | Foreground Service (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`) + `MediaSession` persistent dim notification controls; handle audio focus & Doze mode cleanly. |
| **Real-Time Audio DSP & Shush Loop** | `AVAudioEngine` with `AVAudioSourceNode` (noise synthesis) + dual-buffer crossfade player for custom Shush clips. | `Oboe` (C++) or `AudioTrack` streaming synthesized noise and equal-power crossfaded custom Shush PCM buffers. |
| **Brightness & Wake Lock** | `UIScreen.main.brightness` + sub-minimum black overlay + `isIdleTimerDisabled = true` while nightlight is active. | `WindowManager.LayoutParams.screenBrightness` + black overlay + `FLAG_KEEP_SCREEN_ON`. |
| **Mic (Decibel Check & Shush Capture)** | On-demand `NSMicrophoneUsageDescription` + `AVAudioEngine` input tap (in-memory dBA; local sandbox WAV/PCM for saved Shush). | Runtime `RECORD_AUDIO` permission + `AudioRecord` PCM stream (in-memory dBA; internal app storage WAV/PCM for saved Shush). |
| **Optional Tip Jar** | Apple **StoreKit 2** consumable In-App Purchases (e.g., \$1.99 / \$4.99 / \$9.99). | **Google Play Billing** consumable In-App Purchases (matching tiers). |

---

## 8. Monetization & Launch Positioning (Locked)

- **Model:** **100% Free + Optional Tip Jar**
  - Every core feature (Nightlight, Night Modes, Synthesized Sounds, Record Your Shush, Crib Decibel Check) is completely free with **zero ads, zero paywalls, and zero nagging pop-ups**.
  - A quiet, non-intrusive **"Support this app (Tip Jar)"** entry lives inside the dim settings drawer with 3 consumable tiers (e.g., *Espresso \$1.99*, *Latte \$4.99*, *Full Night's Sleep \$9.99*) using native App Store / Google Play In-App Purchases.
  - Strictly **never** prompt for a tip or rating during night hours or while sound/light is actively soothing the baby.
- **App Store / Play Store Messaging Hook:** Lead directly with what's *missing*:
  - *"100% free. No subscriptions. No ads. No blinding white screens. Calm red light, seamless sleep noise, your own recorded shush, and a built-in crib volume check."*

---

## 9. Decisions Status & Next Steps

- **Target Platforms:** **iOS & Android** *(Locked)*
- **Monetization:** **100% Free + Optional Tip Jar** *(Locked)*
- **Record Your Shush:** **Included in MVP (v1.0)** *(Locked)*

### Remaining Decisions Before Building
1. **Cross-platform framework:** **Flutter** (recommended for smooth gestures & fast startup) or **React Native / Expo** (best if you prefer JavaScript/TypeScript)?
2. **First step:** Jump straight into scaffolding the mobile app project, or build a quick **interactive web preview** first so you can test the dark-room gestures, Night Modes, synthesized sounds, and Shush looper right away?
