import Foundation
import Photos
import UIKit

final class DiscordMediaModule {
    static let shared = DiscordMediaModule()

    struct FetchResponse: Encodable {
        let ok: Bool
        let status: Int
        let statusText: String
        let headers: [String: String]
        let bodyBase64: String
        let error: String?
    }

    private let maxResponseBytes: Int = 15 * 1024 * 1024
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    @MainActor
    func registerModule() {
        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_media",
                displayName: "Discord Media & Cache",
                windowsBinary: "discord_erlpack / media",
                iosFramework: "URLCache + Photos + Keychain",
                version: DPCClientConstants.desktopVersion,
                status: .active,
                detail: "Caché nativa · Fotos · Portapapeles · Keychain"
            )
        )
    }

    func performFetch(
        urlString: String,
        method: String,
        headers: [String: String],
        bodyBase64: String?,
        completion: @escaping (FetchResponse) -> Void
    ) {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            let invalid = FetchResponse(
                ok: false,
                status: 0,
                statusText: "Invalid URL",
                headers: [:],
                bodyBase64: "",
                error: "URL no permitida o inválida: \(urlString)"
            )
            DispatchQueue.main.async { completion(invalid) }
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = method.isEmpty ? "GET" : method.uppercased()
        request.timeoutInterval = 30

        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        if let bodyBase64, !bodyBase64.isEmpty,
           let bodyData = decodeBase64(bodyBase64) {
            request.httpBody = bodyData
        }

        let limitBytes = maxResponseBytes
        let task = session.dataTask(with: request) { data, response, error in
            if let error {
                let failure = FetchResponse(
                    ok: false,
                    status: 0,
                    statusText: "Network Error",
                    headers: [:],
                    bodyBase64: "",
                    error: error.localizedDescription
                )
                DispatchQueue.main.async { completion(failure) }
                return
            }

            let http = response as? HTTPURLResponse
            let statusCode = http?.statusCode ?? 200
            let statusText = HTTPURLResponse.localizedString(forStatusCode: statusCode)

            var normalizedHeaders: [String: String] = [:]
            if let rawHeaders = http?.allHeaderFields {
                for (k, v) in rawHeaders {
                    normalizedHeaders[String(describing: k).lowercased()] = String(describing: v)
                }
            }

            let payload = data ?? Data()
            if payload.count > limitBytes || (http?.expectedContentLength ?? 0) > Int64(limitBytes) {
                let tooLarge = FetchResponse(
                    ok: false,
                    status: 413,
                    statusText: "Payload Too Large",
                    headers: normalizedHeaders,
                    bodyBase64: "",
                    error: "La respuesta excede el límite máximo de 15 MB."
                )
                DispatchQueue.main.async { completion(tooLarge) }
                return
            }

            let result = FetchResponse(
                ok: (200...299).contains(statusCode),
                status: statusCode,
                statusText: statusText,
                headers: normalizedHeaders,
                bodyBase64: payload.base64EncodedString(),
                error: nil
            )
            DispatchQueue.main.async { completion(result) }
        }
        task.resume()
    }

    @MainActor
    func copyText(_ text: String) {
        UIPasteboard.general.string = text
    }

    @MainActor
    func copyImage(base64: String) {
        guard let data = decodeBase64(base64),
              let image = UIImage(data: data) else {
            return
        }
        UIPasteboard.general.image = image
    }

    @MainActor
    func saveImageToPhotos(data: Data, completion: @escaping (Bool, String) -> Void) {
        guard !data.isEmpty, let image = UIImage(data: data) else {
            completion(false, "Los datos de la imagen no son válidos.")
            return
        }

        let isGIF = data.prefix(4) == Data([0x47, 0x49, 0x46, 0x38]) // "GIF8"
        executeSaveImageToPhotos(data: data, image: image, isGIF: isGIF, completion: completion)
    }

    private func executeSaveImageToPhotos(
        data: Data,
        image: UIImage,
        isGIF: Bool,
        completion: @escaping (Bool, String) -> Void
    ) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    completion(false, "Permiso de Fotos denegado. Habilítalo en Ajustes.")
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                if isGIF {
                    let creationRequest = PHAssetCreationRequest.forAsset()
                    creationRequest.addResource(with: .photo, data: data, options: nil)
                } else {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
            }) { success, error in
                DispatchQueue.main.async {
                    if success {
                        completion(true, "Imagen guardada en Fotos.")
                    } else {
                        let reason = error?.localizedDescription ?? "Error desconocido al guardar."
                        completion(false, "No se pudo guardar en Fotos: \(reason)")
                    }
                }
            }
        }
    }

    @MainActor
    func saveImageFromURL(_ urlString: String, completion: @escaping (Bool, String) -> Void) {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            completion(false, "URL de imagen inválida.")
            return
        }

        let task = session.dataTask(with: url) { [weak self] data, _, error in
            if let error {
                DispatchQueue.main.async {
                    completion(false, "No se pudo descargar la imagen: \(error.localizedDescription)")
                }
                return
            }
            guard let data, !data.isEmpty else {
                DispatchQueue.main.async {
                    completion(false, "La imagen descargada está vacía.")
                }
                return
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.saveImageToPhotos(data: data, completion: completion)
                }
            }
        }
        task.resume()
    }

    @MainActor
    func saveBase64File(filename: String, base64: String, from anchorView: UIView?) {
        guard let fileData = decodeBase64(base64) else { return }

        let safeName = sanitizeFilename(filename)
        let downloadsDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiscordDownloads", isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: downloadsDir, withIntermediateDirectories: true)
            let fileURL = downloadsDir.appendingPathComponent(safeName)
            try fileData.write(to: fileURL, options: .atomic)
            presentShareSheet(for: fileURL, from: anchorView)
        } catch {
            // Silently ignore disk write failures to keep native downloads resilient.
        }
    }

    @MainActor
    func presentShareSheet(for fileURL: URL, from anchorView: UIView?) {
        guard let topController = Self.topMostViewController() else { return }

        let activityVC = UIActivityViewController(
            activityItems: [fileURL],
            applicationActivities: nil
        )

        if let popover = activityVC.popoverPresentationController {
            let sourceView = anchorView ?? topController.view
            popover.sourceView = sourceView
            if let bounds = sourceView?.bounds {
                popover.sourceRect = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
            }
            popover.permittedArrowDirections = []
        }

        topController.present(activityVC, animated: true)
    }

    private func decodeBase64(_ input: String) -> Data? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let payload: String
        if let commaRange = trimmed.range(of: ";base64,") {
            payload = String(trimmed[commaRange.upperBound...])
        } else {
            payload = trimmed
        }
        return Data(base64Encoded: payload, options: .ignoreUnknownCharacters)
    }

    private func sanitizeFilename(_ raw: String) -> String {
        let base = URL(fileURLWithPath: raw).lastPathComponent
        let cleaned = base
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty || cleaned == "." || cleaned == ".." {
            return "discord_archivo.bin"
        }
        return cleaned
    }

    @MainActor
    private static func topMostViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }

        let keyWindow = scenes
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first

        guard var top = keyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}
