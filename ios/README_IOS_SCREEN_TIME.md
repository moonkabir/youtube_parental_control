# iOS (iPhone) Screen Time Setup Guide

Apple does **not** allow Android-style `AccessibilityService` or reading other apps' foreground usage directly from a Flutter app. To enforce daily YouTube limits and sleeping hours on iPhone legitimately, Apple requires the **Screen Time API** (`FamilyControls`, `ManagedSettings`, `DeviceActivity`).

## What Is Already Implemented
- `ios/Runner/AppDelegate.swift` and `ios/Runner/ScreenTimeBridge.swift` implement the exact Flutter `MethodChannel` (`com.parentalcontrol.youtube/control`) used by Dart.
- Includes `AuthorizationCenter.shared.requestAuthorization(...)`, `FamilyActivityPicker` to choose YouTube (`ApplicationToken`), and `DeviceActivityCenter` scheduling for daily limits & sleep hours.

## Steps Required When Building for iPhone in Xcode
1. **Generate full Flutter iOS Runner project files** (if not yet initialized with Flutter CLI):
   ```bash
   flutter create --platforms=ios .
   ```
   *(Preserve `ios/Runner/AppDelegate.swift`, `ios/Runner/ScreenTimeBridge.swift`, and `ios/Runner/Info.plist`.)*
2. **Request Apple Family Controls Entitlement**:
   - In your paid Apple Developer Account, request the `com.apple.developer.family-controls` entitlement for your bundle ID.
   - Add the **Family Controls** capability and an **App Group** (`group.com.parentalcontrol.youtube`) to the `Runner` target in Xcode.
3. **Add iOS App Extensions** (Xcode -> File -> New -> Target):
   - **Device Activity Monitor Extension** (`DeviceActivityMonitorExtension`):
     - In `eventDidReachThreshold(_:activity:)` and `intervalDidStart(for:)`, apply `ManagedSettingsStore().shield.applications = selection.applicationTokens`.
     - In `intervalDidEnd(for:)`, clear `ManagedSettingsStore().shield.applications = nil`.
   - **Shield Configuration Extension** (`ShieldConfigurationExtension`):
     - Customize the native iOS block overlay ("Time to take a break! YouTube is currently unavailable.").
4. Set minimum iOS deployment target to **iOS 16.0** in `ios/Podfile` and Xcode Runner target.
