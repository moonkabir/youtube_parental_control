import Flutter
import SwiftUI
import UIKit

#if canImport(FamilyControls) && canImport(ManagedSettings) && canImport(DeviceActivity)
import DeviceActivity
import FamilyControls
import ManagedSettings
#endif

final class ScreenTimeBridge: NSObject, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?
    private let defaults = UserDefaults(suiteName: "group.com.parentalcontrol.youtube") ?? UserDefaults.standard

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }

    func handle(call: FlutterMethodCall, controller: UIViewController, result: @escaping FlutterResult) {
        switch call.method {
        case "getPermissionStatus":
            result(permissionStatusMap())

        case "requestIosFamilyControlsAuth":
            requestFamilyControlsAuthorization(result: result)

        case "presentIosYouTubePicker":
            presentFamilyActivityPicker(from: controller, result: result)

        case "syncPolicy":
            if let args = call.arguments as? [String: Any] {
                syncPolicy(args: args)
            }
            result(nil)

        case "setPinEnabledFlag":
            if let args = call.arguments as? [String: Any],
               let enabled = args["isPinEnabled"] as? Bool {
                defaults.set(enabled, forKey: "isPinEnabled")
            }
            result(nil)

        case "fetchUsageSnapshot":
            // iOS DeviceActivity extensions write daily usage milestones to the shared App Group.
            let todayIso = Self.todayIso()
            let used = defaults.integer(forKey: "ios_used_\(todayIso)")
            result([
                "todayUsedSeconds": used,
                "dailyTotals": [todayIso: used],
                "todaySessions": []
            ])

        case "resetTodayUsage":
            let todayIso = Self.todayIso()
            defaults.set(0, forKey: "ios_used_\(todayIso)")
            clearShieldIfNeeded()
            result(nil)

        case "resetAllUsage":
            clearShieldIfNeeded()
            result(nil)

        default:
            result(nil)
        }
    }

    private func permissionStatusMap() -> [String: Any] {
        var authorized = false
        var hasSelection = false

        #if canImport(FamilyControls)
        if #available(iOS 16.0, *) {
            authorized = AuthorizationCenter.shared.authorizationStatus == .approved
            hasSelection = defaults.data(forKey: "family_activity_selection") != nil
        }
        #endif

        return [
            "usageAccessGranted": false,
            "accessibilityEnabled": false,
            "notificationsGranted": true,
            "batteryOptimizationIgnored": true,
            "familyControlsAuthorized": authorized,
            "youtubeAppSelectedOnIos": hasSelection,
            "isIos": true
        ]
    }

    private func requestFamilyControlsAuthorization(result: @escaping FlutterResult) {
        #if canImport(FamilyControls)
        if #available(iOS 16.0, *) {
            Task {
                do {
                    try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                    DispatchQueue.main.async { result(true) }
                } catch {
                    DispatchQueue.main.async { result(false) }
                }
            }
            return
        }
        #endif
        result(false)
    }

    private func presentFamilyActivityPicker(from controller: UIViewController, result: @escaping FlutterResult) {
        #if canImport(FamilyControls)
        if #available(iOS 16.0, *) {
            var initial = FamilyActivitySelection()
            if let data = defaults.data(forKey: "family_activity_selection"),
               let decoded = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
                initial = decoded
            }

            let pickerView = IosYouTubePickerView(initialSelection: initial) { selection in
                if let selection = selection,
                   let encoded = try? JSONEncoder().encode(selection) {
                    self.defaults.set(encoded, forKey: "family_activity_selection")
                    result(true)
                } else {
                    result(false)
                }
            }
            let host = UIHostingController(rootView: pickerView)
            controller.present(host, animated: true)
            return
        }
        #endif
        result(false)
    }

    private func syncPolicy(args: [String: Any]) {
        for (key, value) in args {
            defaults.set(value, forKey: "policy_\(key)")
        }

        #if canImport(FamilyControls) && canImport(ManagedSettings) && canImport(DeviceActivity)
        if #available(iOS 16.0, *) {
            guard let data = defaults.data(forKey: "family_activity_selection"),
                  let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
                return
            }

            let tempRevoked = (args["tempUnlockRevoked"] as? Bool) ?? true
            let tempExpires = (args["tempUnlockExpiresAtMs"] as? NSNumber)?.int64Value ?? 0
            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

            let store = ManagedSettingsStore()
            if !tempRevoked && nowMs < tempExpires {
                store.shield.applications = nil
                return
            }

            let sleepEnabled = ((args["isSleepScheduleEnabled"] as? Bool) ?? true) &&
                ((args["sleepEnabled"] as? Bool) ?? true)
            let startH = (args["sleepStartHour"] as? Int) ?? 23
            let startM = (args["sleepStartMinute"] as? Int) ?? 0
            let endH = (args["sleepEndHour"] as? Int) ?? 7
            let endM = (args["sleepEndMinute"] as? Int) ?? 0

            let center = DeviceActivityCenter()
            if sleepEnabled {
                let schedule = DeviceActivitySchedule(
                    intervalStart: DateComponents(hour: startH, minute: startM),
                    intervalEnd: DateComponents(hour: endH, minute: endM),
                    repeats: true
                )
                try? center.startMonitoring(DeviceActivityName("sleep_guard"), during: schedule)
            } else {
                center.stopMonitoring([DeviceActivityName("sleep_guard")])
            }

            let dailyEnabled = (args["isDailyLimitEnabled"] as? Bool) ?? true
            let limitMinutes = (args["defaultDailyLimitMinutes"] as? Int) ?? 360
            if dailyEnabled {
                let dailySchedule = DeviceActivitySchedule(
                    intervalStart: DateComponents(hour: 0, minute: 0),
                    intervalEnd: DateComponents(hour: 23, minute: 59),
                    repeats: true
                )
                let event = DeviceActivityEvent(
                    applications: selection.applicationTokens,
                    threshold: DateComponents(minute: limitMinutes)
                )
                try? center.startMonitoring(
                    DeviceActivityName("daily_limit"),
                    during: dailySchedule,
                    events: [DeviceActivityEvent.Name("limit_reached"): event]
                )
            } else {
                center.stopMonitoring([DeviceActivityName("daily_limit")])
                store.shield.applications = nil
            }
        }
        #endif
    }

    private func clearShieldIfNeeded() {
        #if canImport(ManagedSettings)
        if #available(iOS 15.0, *) {
            ManagedSettingsStore().shield.applications = nil
        }
        #endif
    }

    private static func todayIso() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }
}

#if canImport(FamilyControls)
@available(iOS 16.0, *)
private struct IosYouTubePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selection: FamilyActivitySelection
    let onComplete: (FamilyActivitySelection?) -> Void

    init(
        initialSelection: FamilyActivitySelection,
        onComplete: @escaping (FamilyActivitySelection?) -> Void
    ) {
        _selection = State(initialValue: initialSelection)
        self.onComplete = onComplete
    }

    var body: some View {
        NavigationStack {
            FamilyActivityPicker(selection: $selection)
                .navigationTitle("Select YouTube")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            onComplete(nil)
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            onComplete(selection)
                            dismiss()
                        }
                    }
                }
        }
    }
}
#endif
