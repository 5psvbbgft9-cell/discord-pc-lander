import SwiftUI
import UIKit

@MainActor
final class DiscordAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Keep host RAM ultra-lean (1 MB) so iOS Jetsam spares WKWebView WebContent while keeping 32 MB disk cache.
        URLCache.shared = URLCache(
            memoryCapacity: 1 * 1024 * 1024,
            diskCapacity: 32 * 1024 * 1024
        )

        let prefs = DiscordPreferences.shared
        // Preload Equicord off the main thread immediately while SwiftUI mounts the first frame.
        if prefs.equicordEnabled {
            DiscordUpdaterModule.shared.prewarmAssetsInBackground()
        }

        DiscordModuleRegistry.shared.bootstrapAll()
        OrientationManager.shared.apply(prefs.orientationMode)
        DiscordVoiceModule.shared.configureIdleAudio()
        DiscordKrispModule.shared.applyConfiguration(
            enabled: prefs.krispEnabled,
            noiseGateDB: prefs.krispNoiseGateDB
        )
        application.isIdleTimerDisabled = prefs.keepScreenAwake
        prewarmDiscordConnections()
        LanderOTAUpdater.shared.scheduleSilentAutoCheckOnLaunch()
        return true
    }

    func applicationDidReceiveMemoryWarning(_ application: UIApplication) {
        // Shed non-essential host RAM immediately so iOS Jetsam does NOT terminate WKWebView's WebContent process.
        URLCache.shared.removeAllCachedResponses()
        DiscordUpdaterModule.shared.releaseTransientMemory()
        DiscordVoiceModule.shared.clearSFXCache()
        DiscordRustBridge.shared.cacheClear()
    }

    private func prewarmDiscordConnections() {
        // Preconnect only CDN & Gateway after a short yield so WKWebView gets 100% network priority on /app launch.
        let endpoints = [
            "https://cdn.discordapp.com",
            "https://gateway.discord.gg"
        ].compactMap(URL.init(string:))

        Task.detached(priority: .background) {
            try? await Task.sleep(nanoseconds: 180_000_000)
            await withTaskGroup(of: Void.self) { group in
                for url in endpoints {
                    group.addTask {
                        var request = URLRequest(url: url)
                        request.httpMethod = "HEAD"
                        request.timeoutInterval = 2.5
                        request.cachePolicy = .useProtocolCachePolicy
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
            LanderGuardRootView()
                .onOpenURL { url in
                    NotificationCenter.default.post(
                        name: .discordDeepLinkReceived,
                        object: url
                    )
                }
        }
    }
}
