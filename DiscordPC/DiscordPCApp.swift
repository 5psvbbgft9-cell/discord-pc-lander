import SwiftUI
import UIKit

@MainActor
final class DiscordAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        URLCache.shared = URLCache(
            memoryCapacity: 128 * 1024 * 1024,
            diskCapacity: 512 * 1024 * 1024
        )
        prewarmDiscordEndpoints()

        let prefs = DiscordPreferences.shared
        DiscordModuleRegistry.shared.bootstrapAll()
        DiscordClientStore.shared.bootstrap()
        OrientationManager.shared.apply(prefs.orientationMode)
        DiscordVoiceModule.shared.configureIdleAudio()
        DiscordKrispModule.shared.applyConfiguration(
            enabled: prefs.krispEnabled,
            noiseGateDB: prefs.krispNoiseGateDB
        )
        application.isIdleTimerDisabled = prefs.keepScreenAwake
        return true
    }

    private func prewarmDiscordEndpoints() {
        let endpoints = [
            "https://discord.com/api/v9/gateway",
            "https://cdn.discordapp.com"
        ].compactMap(URL.init(string:))

        Task.detached(priority: .utility) {
            await withTaskGroup(of: Void.self) { group in
                for url in endpoints {
                    group.addTask {
                        var request = URLRequest(url: url)
                        request.httpMethod = "HEAD"
                        request.timeoutInterval = 4
                        request.cachePolicy = .reloadIgnoringLocalCacheData
                        _ = try? await URLSession.shared.data(for: request)
                    }
                }
            }
        }
    }

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        OrientationManager.shared.supportedMask
    }
}

@main
struct DiscordPCApp: App {
    @UIApplicationDelegateAdaptor(DiscordAppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    NotificationCenter.default.post(
                        name: .discordDeepLinkReceived,
                        object: url
                    )
                }
        }
    }
}
