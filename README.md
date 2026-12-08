# YouTube Parental Control & Screen Time Manager

A cross-platform **Flutter** parental control and screen-time management app built for **Android** (with native `AccessibilityService` + `UsageStatsManager` + `WorkManager`) and **iOS** (bridged to Apple `FamilyControls` / `ManagedSettings` / `DeviceActivity`).

Repository: [https://github.com/moonkabir/youtube_parental_control](https://github.com/moonkabir/youtube_parental_control)

---

## Key Features

- **Foreground-Only YouTube Monitoring:** Counts active on-screen YouTube usage only (ignores background audio and screen-off time), tracks sessions locally in SQLite, reconciles with `UsageStatsManager`, and resets automatically at midnight.
- **Daily Screen-Time Limits:** Configurable from **15 minutes to 12 hours** (default **6 hours**), plus custom per-weekday limits (Mon–Sun) and a master enable/disable toggle.
- **Sleep Schedule / Restricted Hours:** Configurable blocking window (default **11:00 PM – 7:00 AM**) supporting overnight cross-midnight ranges in the device's local timezone.
- **Secret / Stealth Blocking Mode (Default ON):** When restricted, YouTube playback pauses immediately, any floating Picture-in-Picture (PiP) player is dismissed, and the phone silently returns to the Home Screen without exposing parental dashboard info. *(Can be toggled off in Parent Settings to show the full-screen blocking card.)*
- **Parent PIN Security & Temporary Unlock:** Protects settings with a 4–6 digit PIN hashed via **PBKDF2-HMAC-SHA256** and stored in Android Keystore / iOS Keychain, with 5-attempt lockout protection and **5m / 15m / 30m / 1h** temporary unlocks.
- **Analytics & Material 3 UI:** Light & Dark themes, circular usage gauge, Daily / Weekly / Monthly bar charts, Most-Used Days ranking, and all 10 screens (Splash, Onboarding, Permission Setup, Dashboard, Statistics, Screen-Time Settings, Sleep Schedule, PIN Setup, Blocking Screen, App Settings).

---

## Architecture

- **Flutter (`lib/`):** Shared Material 3 UI, `ChangeNotifier` state (`AppController`), local SQLite (`sqflite`), PBKDF2 PIN security (`flutter_secure_storage` + `crypto`), and domain restriction evaluator.
- **Native Android (`android/`):** Kotlin `YouTubeMonitorAccessibilityService`, `UsageSessionTracker`, `NativeControlStore`, `BlockingActivity`, `BootAndTimeReceiver`, and `WorkManager` (`MidnightResetWorker`, `UsageSyncWorker`) bridged over `MethodChannel` (`com.parentalcontrol.youtube/control`) and `EventChannel` (`com.parentalcontrol.youtube/usage_events`).
- **Native iOS (`ios/`):** Swift `ScreenTimeBridge` implementing the same channel contract for Apple's Screen Time API (`FamilyControls`, `ManagedSettings`, `DeviceActivity`). See [ios/README_IOS_SCREEN_TIME.md](ios/README_IOS_SCREEN_TIME.md) for Xcode setup.

---

## How to Find & Build From GitHub

### 1. Find the Repository
Open:
`https://github.com/moonkabir/youtube_parental_control`

> **Note on APK downloads:** Compiled `.apk` files are excluded from Git commits via `.gitignore`. To download the `.apk` directly on a phone from GitHub, check the repository's **Releases** page (`https://github.com/moonkabir/youtube_parental_control/releases`) or build from source using the steps below.

### 2. Clone & Build From Source (Android)

**Prerequisites:** Flutter SDK (`3.x`), OpenJDK 17, Android SDK (API 36 / 35).

```bash
git clone https://github.com/moonkabir/youtube_parental_control.git
cd youtube_parental_control
flutter pub get
flutter test
```

Build compact per-architecture APKs (`~16–19 MB` each) or a slim universal ARM APK (`~34 MB`):

```bash
# Smaller device-specific APKs (arm64-v8a & armeabi-v7a)
flutter build apk --release --split-per-abi

# Single ARM APK compatible with both 32-bit and 64-bit Android phones
flutter build apk --release --target-platform android-arm,android-arm64
```

Output APKs are generated in `build/app/outputs/flutter-apk/`.

> **Signing note:** `android/app/*.jks` is excluded from Git for security. When building from a fresh clone, Gradle automatically falls back to debug signing unless you place your own release keystore at `android/app/youtube-parental-release.jks`.

### 3. Android Phone Setup After Installing
1. Open **YouTube Parental Control** and complete **Permission Setup**:
   - **Accessibility Service** (*YouTube Screen Time Guard*)
   - **Usage Access**
   - **Notifications** & **Unrestricted Battery** (recommended)
2. **Android 13+ Sideloaded APK Note:** If the Accessibility toggle is grayed out, tap **Restricted Settings Help → Open App Info → ⋮ (top right) → Allow restricted settings**, then enable the service.

### 4. Building for iPhone (iOS)
See [ios/README_IOS_SCREEN_TIME.md](ios/README_IOS_SCREEN_TIME.md) for adding the `com.apple.developer.family-controls` entitlement, App Group, and `DeviceActivityMonitor` / `ShieldConfiguration` extensions in Xcode.
