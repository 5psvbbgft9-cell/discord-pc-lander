import Combine
import Foundation
import UIKit

@MainActor
final class DiscordAssetCacheModule: ObservableObject {
    static let shared = DiscordAssetCacheModule()

    @Published private(set) var statusSummary: String = "Caché nativa lista"
    @Published private(set) var cachedImageCount: Int = 0

    private let imageCache = NSCache<NSString, UIImage>()
    private var trackedImageKeys: Set<String> = []

    private init() {
        imageCache.countLimit = 250
        imageCache.totalCostLimit = 64 * 1024 * 1024
        refreshStatusSummary()
    }

    func registerModule() {
        refreshStatusSummary()
        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_media",
            status: .active,
            detail: "Caché nativa (\(statusSummary)) · Fotos · Keychain"
        )
    }

    func cachedImage(forKey key: String) -> UIImage? {
        imageCache.object(forKey: key as NSString)
    }

    func storeImage(_ image: UIImage, forKey key: String) {
        let estimatedCost = Int(image.size.width * image.size.height * image.scale * image.scale * 4.0)
        imageCache.setObject(image, forKey: key as NSString, cost: max(1, estimatedCost))
        trackedImageKeys.insert(key)
        cachedImageCount = trackedImageKeys.count
    }

    func diskCacheSummary() -> String {
        let diskBytes = Int64(URLCache.shared.currentDiskUsage)
        let memBytes = Int64(URLCache.shared.currentMemoryUsage)
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        let diskStr = formatter.string(fromByteCount: diskBytes)
        let memStr = formatter.string(fromByteCount: memBytes)
        let summary = "Disco: \(diskStr) · Memoria: \(memStr)"
        statusSummary = summary
        return summary
    }

    func clearDiskCache() {
        imageCache.removeAllObjects()
        trackedImageKeys.removeAll()
        cachedImageCount = 0
        URLCache.shared.removeAllCachedResponses()

        let downloadsDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiscordDownloads", isDirectory: true)
        try? FileManager.default.removeItem(at: downloadsDir)

        let summary = diskCacheSummary()
        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_media",
            status: .active,
            detail: "Caché limpiada (\(summary)) · Fotos · Keychain"
        )
    }

    private func refreshStatusSummary() {
        _ = diskCacheSummary()
    }
}
