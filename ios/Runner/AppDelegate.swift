import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
    private let bridge = ScreenTimeBridge()

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)

        if let controller = window?.rootViewController as? FlutterViewController {
            let methodChannel = FlutterMethodChannel(
                name: "com.parentalcontrol.youtube/control",
                binaryMessenger: controller.binaryMessenger
            )
            methodChannel.setMethodCallHandler { [weak self] call, result in
                self?.bridge.handle(call: call, controller: controller, result: result)
            }

            let eventChannel = FlutterEventChannel(
                name: "com.parentalcontrol.youtube/usage_events",
                binaryMessenger: controller.binaryMessenger
            )
            eventChannel.setStreamHandler(bridge)
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
}
