import AVKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ControlCenterSheet: View {
    @ObservedObject var preferences: DiscordPreferences
    @ObservedObject var controller: DesktopWebController
    @ObservedObject private var voiceModule: DiscordVoiceModule
    @ObservedObject private var krispModule: DiscordKrispModule
    @ObservedObject private var clipsModule: DiscordClipsModule
    @ObservedObject private var equicordManager: DiscordUpdaterModule
    @ObservedObject private var moduleRegistry: DiscordModuleRegistry

    let onRequireWebViewReload: () -> Void
    let onClose: () -> Void

    @MainActor
    init(
        preferences: DiscordPreferences,
        controller: DesktopWebController,
        onRequireWebViewReload: @escaping () -> Void,
        onClose: @escaping () -> Void = {}
    ) {
        self._preferences = ObservedObject(wrappedValue: preferences)
        self._controller = ObservedObject(wrappedValue: controller)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
        self._krispModule = ObservedObject(wrappedValue: DiscordKrispModule.shared)
        self._clipsModule = ObservedObject(wrappedValue: DiscordClipsModule.shared)
        self._equicordManager = ObservedObject(wrappedValue: DiscordUpdaterModule.shared)
        self._moduleRegistry = ObservedObject(wrappedValue: DiscordModuleRegistry.shared)
        self.onRequireWebViewReload = onRequireWebViewReload
        self.onClose = onClose
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject private var otaUpdater = LanderOTAUpdater.shared
    @ObservedObject private var guardClient = LanderGuardClient.shared
    @ObservedObject private var nativeVoice = DiscordNativeVoiceEngine.shared
    @State private var showOTAFileImporter: Bool = false
    @State private var showOTAAdvancedChannel: Bool = false
    @State private var copiedIPASourceFeed: Bool = false

    @State private var isUpdatingEquicord: Bool = false
    @State private var equicordFeedback: String? = nil
    @State private var equicordFeedbackIsError: Bool = false
    @State private var rpcFeedback: String? = nil
    @State private var diskCacheSummaryText: String = ""
    @State private var rustStats: RustEngineStats = DiscordRustBridge.shared.engineStats()
    @State private var draggingZoomW: Double? = nil
    @State private var draggingZoomH: Double? = nil
    @State private var liveInputVolPercent: Double = 100.0
    @State private var showThemeStudio: Bool = false
    @ObservedObject private var bgManager = DiscordBackgroundManager.shared

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)
    private let zoomPresets: [Int] = [10, 25, 45, 65, 100, 150, 250, 500]
    private let monitorPresets: [(label: String, width: Double)] = [
        ("HD", 1280),
        ("1080p", 1920),
        ("2K", 2560),
        ("3K", 3200),
        ("4K", 3840),
        ("5K", 5120)
    ]

    private var liveZoomWidthBinding: Binding<Double> {
        Binding(
            get: {
                draggingZoomW ?? (preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom)
            },
            set: { newValue in
                let clamped = min(max(newValue, 0.01), 5.00)
                draggingZoomW = clamped
                let hVal = preferences.lockZoomAspect
                    ? clamped
                    : (draggingZoomH ?? (preferences.scaleMode == .custom ? preferences.customZoomHeight : controller.currentZoomHeight))
                if preferences.lockZoomAspect {
                    draggingZoomH = clamped
                }
                controller.previewZoomLive(widthZoom: clamped, heightZoom: hVal)
            }
        )
    }

    private var liveZoomHeightBinding: Binding<Double> {
        Binding(
            get: {
                draggingZoomH ?? (preferences.scaleMode == .custom ? preferences.customZoomHeight : controller.currentZoomHeight)
            },
            set: { newValue in
                let clamped = min(max(newValue, 0.01), 5.00)
                draggingZoomH = clamped
                let wVal = preferences.lockZoomAspect
                    ? clamped
                    : (draggingZoomW ?? (preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom))
                if preferences.lockZoomAspect {
                    draggingZoomW = clamped
                }
                controller.previewZoomLive(widthZoom: wVal, heightZoom: clamped)
            }
        )
    }

    private var activeModulesCount: Int {
        moduleRegistry.modules.filter { $0.status == .active }.count
    }

    private var formattedClipDuration: String {
        let mins = clipsModule.recordingSeconds / 60
        let secs = clipsModule.recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func closeSheet() {
        onClose()
        dismiss()
    }

    var body: some View {
        NavigationStack {
            List {
                // MARK: Header v10.32 Pro + Wider 2.0 Fix + Paneos Studio VSTs
                // MARK: Licencia Lander Guard (Ed25519 + HWID + AES-256)
                Section {
                    HStack {
                        Label("Titular", systemImage: "checkmark.shield.fill")
                            .foregroundColor(discordGreen)
                        Spacer()
                        Text(guardClient.activeLabel.isEmpty ? "Activa" : guardClient.activeLabel)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                    }

                    HStack {
                        Text("Duración")
                            .foregroundColor(.white.opacity(0.75))
                        Spacer()
                        Text(guardClient.formattedExpiration)
                            .font(.caption.monospaced())
                            .foregroundColor(.white.opacity(0.9))
                    }

                    HStack {
                        Text("Hook cifrado (RAM)")
                            .foregroundColor(.white.opacity(0.75))
                        Spacer()
                        Text(guardClient.activeHookVersion.isEmpty ? "AES-256-GCM" : "v\(guardClient.activeHookVersion) · AES-256")
                            .font(.caption.monospaced())
                            .foregroundColor(discordBlurple)
                    }

                    HStack {
                        Text("HWID iPhone")
                            .foregroundColor(.white.opacity(0.75))
                        Spacer()
                        Text("\(guardClient.shortHWID)…")
                            .font(.caption2.monospaced())
                            .foregroundColor(.white.opacity(0.65))
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        Task { await guardClient.revalidateIfUnlocked() }
                    } label: {
                        Label("Sincronizar licencia y Hook cifrado", systemImage: "arrow.triangle.2.circlepath")
                            .foregroundColor(discordBlurple)
                    }

                    Button(role: .destructive) {
                        DiscordUtilsModule.shared.triggerContextMenuHaptic()
                        guardClient.signOutLicenseOnThisDevice()
                        dismiss()
                    } label: {
                        Label("Cerrar licencia en este iPhone", systemImage: "lock.open.trianglebadge.exclamationmark")
                    }
                } header: {
                    Text("Seguridad Lander Guard (v11.0)")
                } footer: {
                    Text("Tu Key está vinculada únicamente a este iPhone con verificación Ed25519. El Hook se descifra solo en RAM y nunca se guarda en texto plano en el IPA.")
                        .font(.caption2)
                }
                .listRowBackground(discordSurface)

                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(discordBlurple.opacity(0.2))
                                .frame(width: 40, height: 40)
                            Image(systemName: "desktopcomputer")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(discordBlurple)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("Discord PC by lander")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                Text("v12.38.0 Pro")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(discordBlurple)
                                    )
                            }

                            HStack(spacing: 6) {
                                identityBadgeView

                                Text("\(activeModulesCount)/\(max(moduleRegistry.modules.count, 11)) módulos")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.72))
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 2)

                    HStack {
                        Text("Motor ARM64 Rust + Shakaz 510k")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text("v\(rustStats.version) · \(rustStats.arch) · arRPC :\(rustStats.arrpcPort > 0 ? Int(rustStats.arrpcPort) : 6463)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(discordGreen)
                    }

                    HStack {
                        Label("RAM Host (Swift · WebKit aparte)", systemImage: "memorychip")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text(String(format: "%.0f MB", DiscordUtilsModule.shared.currentMemoryUsageMB()))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(discordGreen)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(discordGreen.opacity(0.16))
                            )
                    }
                }
                .listRowBackground(discordSurface)

                // MARK: Actualizaciones en Caliente (OTA · Sin reinstalar IPA)
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Motor Hook / Parches", systemImage: "bolt.horizontal.circle.fill")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                            Spacer()
                            Text("v\(otaUpdater.activeOTAVersion)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(otaUpdater.hasOTAOverride ? discordGreen : .white.opacity(0.9))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill((otaUpdater.hasOTAOverride ? discordGreen : discordBlurple).opacity(0.2))
                                )
                        }

                        HStack(spacing: 6) {
                            Text("Origen: \(otaUpdater.activeSourceLabel)")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.72))
                            if !otaUpdater.activeShaShort.isEmpty {
                                Text("· SHA \(otaUpdater.activeShaShort)")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundColor(discordGreen.opacity(0.9))
                            }
                            Spacer()
                            Text("IPA v\(otaUpdater.currentNativeVersion)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.white.opacity(0.55))
                        }

                        if !otaUpdater.activeModuleBadges.isEmpty {
                            HStack(spacing: 4) {
                                Text("Módulos OTA:")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.62))
                                Text(otaUpdater.activeModuleBadges.joined(separator: " · "))
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(discordGreen)
                            }
                        }

                        if !otaUpdater.activeChangelog.isEmpty {
                            Text(otaUpdater.activeChangelog)
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.78))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if !otaUpdater.lastStatusMessage.isEmpty {
                            Text(otaUpdater.lastStatusMessage)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(otaUpdater.lastStatusIsError ? discordRed : discordGreen)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 2)

                    Toggle(isOn: $otaUpdater.autoCheckEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Buscar OTA Pro automático al abrir")
                                .font(.subheadline)
                                .foregroundColor(.white)
                            Text("Actualiza Core Discord, UX, DC #2, Meter, Hook y Config sin reinstalar IPA.")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.62))
                        }
                    }

                    Button {
                        runLanderOTACheck(force: false)
                    } label: {
                        HStack {
                            if otaUpdater.isChecking {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(0.85)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                    .foregroundColor(discordGreen)
                            }
                            Text(otaUpdater.isChecking ? "Verificando y validando SHA-256..." : "Buscar y aplicar actualización OTA")
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                            Spacer()
                        }
                    }
                    .disabled(otaUpdater.isChecking)

                    Button {
                        runLanderOTACheck(force: true)
                    } label: {
                        Label("Forzar descarga completa OTA", systemImage: "arrow.down.circle")
                            .foregroundColor(.white.opacity(0.9))
                    }
                    .disabled(otaUpdater.isChecking)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        showOTAFileImporter = true
                    } label: {
                        Label("Importar lander_hook.js desde Archivos", systemImage: "folder.badge.plus")
                            .foregroundColor(discordBlurple)
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        UIPasteboard.general.string = otaUpdater.ipaSourceURLString
                        copiedIPASourceFeed = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            copiedIPASourceFeed = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: copiedIPASourceFeed ? "checkmark.circle.fill" : "link.badge.plus")
                                .foregroundColor(copiedIPASourceFeed ? discordGreen : .cyan)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(copiedIPASourceFeed ? "Fuente IPA copiada al portapapeles" : "Copiar Fuente IPA (SideStore / AltStore / Feather / ESign)")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                                Text("Agrégala una vez a tu instalador para actualizar IPA en 1 toque.")
                                    .font(.caption2)
                                    .foregroundColor(.white.opacity(0.62))
                            }
                            Spacer()
                        }
                    }

                    if otaUpdater.nativeIPAUpdateAvailable,
                       let ipaURL = URL(string: otaUpdater.ipaDownloadURLString) {
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            openURL(ipaURL)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "sparkles")
                                    .foregroundColor(.yellow)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Nueva IPA nativa v\(otaUpdater.latestNativeVersion) disponible")
                                        .font(.caption)
                                        .fontWeight(.bold)
                                        .foregroundColor(.white)
                                    Text("Toca para descargar la IPA actualizada (cambios Swift/Rust).")
                                        .font(.caption2)
                                        .foregroundColor(.white.opacity(0.72))
                                }
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                                    .foregroundColor(.white.opacity(0.8))
                            }
                        }
                    }

                    DisclosureGroup("Canal OTA personalizado", isExpanded: $showOTAAdvancedChannel) {
                        VStack(alignment: .leading, spacing: 6) {
                            TextField(
                                "URL de manifest.json (vacío = GitHub oficial)",
                                text: $otaUpdater.customManifestURL
                            )
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .keyboardType(.URL)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.white)

                            Text("Por defecto usa tu repositorio público discord-pc-lander-ota (SHA-256 verificado).")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.55))
                        }
                        .padding(.top, 4)
                    }
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))

                    if otaUpdater.hasOTAOverride {
                        Button(role: .destructive) {
                            DiscordUtilsModule.shared.triggerContextMenuHaptic()
                            otaUpdater.restoreFactoryBundled()
                        } label: {
                            Label("Restaurar versión de fábrica (IPA)", systemImage: "arrow.uturn.backward.circle")
                        }
                    }
                } header: {
                    Text("Actualizaciones en Caliente (OTA Pro v2 · Sin reinstalar IPA)")
                } footer: {
                    Text("Actualiza Core WebRTC/Voz, UX, DC #2, Real Meter, Hook y Config al instante con validación SHA-256 + sintaxis JS y auto-rollback anti-fallos. Para cambios nativos Swift/Rust usa la Fuente IPA en 1 toque.")
                        .font(.caption2)
                }
                .listRowBackground(discordSurface)

                // MARK: Zoom PC Independiente — Ancho y Largo (1% – 500%)
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Resolución virtual")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                            Spacer()
                            Text("\(controller.effectiveDesktopWidth)×\(controller.effectiveDesktopHeight) px")
                                .font(.system(.footnote, design: .monospaced))
                                .fontWeight(.bold)
                                .foregroundColor(discordGreen)
                        }

                        // ANCHO (Width 1% - 500%)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Ancho (1% – 500%)")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white.opacity(0.9))
                                Spacer()
                                Text("\(Int(round(liveZoomWidthBinding.wrappedValue * 100)))%")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(discordBlurple)
                            }
                            HStack(spacing: 10) {
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    draggingZoomW = nil
                                    draggingZoomH = nil
                                    controller.adjustZoomSmooth(delta: -0.05)
                                } label: {
                                    Text("-5%")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                                }
                                .buttonStyle(.plain)

                                Slider(value: liveZoomWidthBinding, in: 0.01...5.00, step: 0.01) { editing in
                                    if !editing {
                                        let finalW = draggingZoomW ?? liveZoomWidthBinding.wrappedValue
                                        let finalH = preferences.lockZoomAspect ? finalW : (draggingZoomH ?? liveZoomHeightBinding.wrappedValue)
                                        draggingZoomW = nil
                                        draggingZoomH = nil
                                        controller.commitZoom(widthZoom: finalW, heightZoom: finalH)
                                    }
                                }
                                .tint(discordBlurple)

                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    draggingZoomW = nil
                                    draggingZoomH = nil
                                    controller.adjustZoomSmooth(delta: 0.05)
                                } label: {
                                    Text("+5%")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // LARGO (Height 1% - 500%)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Largo (1% – 500%)")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white.opacity(0.9))
                                Spacer()
                                Text("\(Int(round(liveZoomHeightBinding.wrappedValue * 100)))%")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(discordGreen)
                            }
                            HStack(spacing: 10) {
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    draggingZoomW = nil
                                    draggingZoomH = nil
                                    controller.adjustZoomHeightSmooth(delta: -0.05)
                                } label: {
                                    Text("-5%")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                                }
                                .buttonStyle(.plain)

                                Slider(value: liveZoomHeightBinding, in: 0.01...5.00, step: 0.01) { editing in
                                    if !editing {
                                        let finalH = draggingZoomH ?? liveZoomHeightBinding.wrappedValue
                                        let finalW = preferences.lockZoomAspect ? finalH : (draggingZoomW ?? liveZoomWidthBinding.wrappedValue)
                                        draggingZoomW = nil
                                        draggingZoomH = nil
                                        controller.commitZoom(widthZoom: finalW, heightZoom: finalH)
                                    }
                                }
                                .tint(discordGreen)

                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    draggingZoomW = nil
                                    draggingZoomH = nil
                                    controller.adjustZoomHeightSmooth(delta: 0.05)
                                } label: {
                                    Text("+5%")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Toggle("Mover Ancho y Largo juntos", isOn: $preferences.lockZoomAspect)
                            .font(.caption)
                            .tint(discordBlurple)

                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            draggingZoomW = nil
                            draggingZoomH = nil
                            controller.applyCurvedMonitorPreset()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "rectangle.wide.badge.checkmark")
                                    .font(.system(size: 13, weight: .bold))
                                Text("Monitor Curvo Ultrawide (21:9 Panorámico)")
                                    .font(.system(size: 12, weight: .bold))
                                Spacer()
                                Text("1-TAP")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.white.opacity(0.2)))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(discordGreen.opacity(0.9))
                            )
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 6) {
                            ForEach(monitorPresets, id: \.label) { preset in
                                let isNear = preferences.scaleMode == .custom
                                    && abs(controller.effectiveDesktopWidth - Int(preset.width)) < 90
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    draggingZoomW = nil
                                    draggingZoomH = nil
                                    controller.setTargetVirtualResolution(widthPixels: preset.width)
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(preset.label)
                                            .font(.system(size: 10, weight: .bold))
                                        Text("\(Int(preset.width))px")
                                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                            .opacity(0.75)
                                    }
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(isNear ? discordBlurple : discordDarkBG)
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                draggingZoomW = nil
                                draggingZoomH = nil
                                preferences.scaleMode = .auto
                                controller.applyZoom()
                            } label: {
                                VStack(spacing: 2) {
                                    Text("Auto")
                                        .font(.system(size: 10, weight: .bold))
                                    Text("Ajustar")
                                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                        .opacity(0.75)
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(preferences.scaleMode == .auto ? discordBlurple : discordDarkBG)
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(zoomPresets, id: \.self) { pct in
                                    let isSelected = preferences.scaleMode == .custom
                                        && Int(round(preferences.customZoom * 100)) == pct
                                        && Int(round(preferences.customZoomHeight * 100)) == pct
                                    Button {
                                        DiscordUtilsModule.shared.triggerLightHaptic()
                                        draggingZoomW = nil
                                        draggingZoomH = nil
                                        let v = Double(pct) / 100.0
                                        controller.commitZoom(widthZoom: v, heightZoom: v)
                                    } label: {
                                        Text("\(pct)%")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .background(
                                                Capsule(style: .continuous)
                                                    .fill(isSelected ? discordBlurple : discordDarkBG)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        HStack {
                            Text("1%")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("Ancho y Largo 1%–500% · Sin bugs en perfil ni ajustes")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Text("500%")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 2)

                    Toggle("Monitor PC 16:9 (Bordes negros)", isOn: $preferences.pcAspectFit16x9)
                        .tint(discordBlurple)

                    Toggle("Respetar márgenes seguros laterales (notch)", isOn: $preferences.respectHorizontalSafeArea)
                        .tint(discordBlurple)
                } header: {
                    Text("Zoom PC — Ancho y Largo (1% – 500%)")
                } footer: {
                    Text("Toca 3 veces seguidas la pantalla (o agita el iPhone) para abrir este panel invisible")
                }
                .listRowBackground(discordSurface)

                // MARK: Modo Invisible (Anti-Capturas y Transmisiones)
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(discordGreen)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(discordGreen.opacity(0.16))
                            )

                        Text("Esta interfaz es 100% invisible en capturas, grabaciones y transmisiones")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(discordGreen)
                    }
                    .padding(.vertical, 2)

                    Toggle("Ocultar teclado al grabar/transmitir", isOn: $preferences.hideKeyboardWhileRecording)
                        .tint(discordBlurple)

                    Toggle(isOn: Binding(
                        get: { preferences.hookVisible },
                        set: { newVal in
                            if newVal && !preferences.hookEnabled {
                                preferences.hookEnabled = true
                            }
                            preferences.hookVisible = newVal
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mostrar panel flotante del Hook (by lander)")
                            Text("100% invisible en capturas, grabaciones y Go Live · solo tú lo ves")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Tamaño del Hook y Plugins")
                                .font(.system(size: 14, weight: .medium))
                            Spacer()
                            Text("\(Int(round(preferences.hookScale * 100)))%")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(discordBlurple)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(discordBlurple.opacity(0.16))
                                )
                        }

                        Text("Reduce o ajusta el panel del Hook y todos los plugins VST juntos (ideal en horizontal)")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Slider(value: $preferences.hookScale, in: 0.50...1.10, step: 0.05)
                            .tint(discordBlurple)

                        HStack(spacing: 8) {
                            ForEach([0.55, 0.70, 0.85, 1.00], id: \.self) { preset in
                                let isSelected = abs(preferences.hookScale - preset) < 0.026
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    preferences.hookScale = preset
                                } label: {
                                    Text("\(Int(round(preset * 100)))%")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(isSelected ? discordBlurple : discordDarkBG.opacity(0.85))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                        .stroke(isSelected ? discordBlurple : Color.white.opacity(0.12), lineWidth: 1)
                                                )
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        if !preferences.hookEnabled {
                            preferences.hookEnabled = true
                        }
                        preferences.hookVisible = true
                        closeSheet()
                    } label: {
                        HStack {
                            Spacer()
                            Label("Abrir / Ver panel del Hook ahora", systemImage: "slider.vertical.3")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(discordBlurple)
                        )
                    }
                    .buttonStyle(.plain)

                    Toggle("Mostrar barra flotante de Zoom", isOn: $preferences.showFloatingControlPill)
                        .tint(discordBlurple)

                    Toggle(isOn: $preferences.streamProofMode) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Protección Stream-Proof activa")
                            Text(controller.isStreamStealthActive
                                 ? "Captura/transmisión detectada · modo sigilo activo"
                                 : "Oculta automáticamente overlays en capturas, AirPlay y Go Live")
                                .font(.caption)
                                .foregroundColor(controller.isStreamStealthActive ? discordGreen : .secondary)
                        }
                    }
                    .tint(discordBlurple)
                } header: {
                    Text("Modo Invisible (Anti-Capturas y Transmisiones)")
                }
                .listRowBackground(discordSurface)

                // MARK: Banner y Fondo Discord Studio (Estilo Hook)
                Section {
                    Picker("Modo de Fondo", selection: $preferences.bgDisplayMode) {
                        ForEach(DiscordBackgroundDisplayMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    if preferences.bgDisplayMode != .off {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Transparencia de Discord (Ver más el fondo)")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.88))
                                Spacer()
                                Text("\(Int(round((1.0 - preferences.bgPanelOpacity) * 100)))%")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(discordGreen)
                            }
                            Slider(
                                value: Binding(
                                    get: { 1.0 - preferences.bgPanelOpacity },
                                    set: { preferences.bgPanelOpacity = min(max(1.0 - $0, 0.08), 0.96) }
                                ),
                                in: 0.04...0.92,
                                step: 0.01
                            )
                            .tint(Color(hexString: preferences.bgAccentHex))
                        }
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        showThemeStudio = true
                    } label: {
                        HStack {
                            Spacer()
                            Label("Banner y Fondo Studio (Perillas · Colores · Foto/GIF/Video)", systemImage: "paintpalette.fill")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(hexString: preferences.bgAccentHex))
                        )
                    }
                    .buttonStyle(.plain)

                    HStack {
                        Text(bgManager.statusMessage)
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.68))
                        Spacer()
                        if preferences.bgDisplayMode != .off {
                            Text(preferences.bgPresetName)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(discordBlurple)
                        }
                    }
                } header: {
                    Text("Personalización Discord (Banner y Fondo Pro)")
                }
                .listRowBackground(discordSurface)

                // MARK: Identidad PC & Interfaz
                Section {
                    HStack {
                        Text("Identidad activa")
                            .foregroundColor(.white.opacity(0.85))
                        Spacer()
                        identityBadgeView
                    }

                    Toggle("Modo DiscordNative completo", isOn: $preferences.fullDesktopNativeShim)
                        .tint(discordBlurple)

                    Picker("Canal de lanzamiento", selection: $preferences.releaseChannel) {
                        ForEach(DiscordReleaseChannel.allCases) { channel in
                            Text(channel.title).tag(channel)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Servidor activo")
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text(preferences.releaseChannel.appURL.host ?? "discord.com")
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundColor(.secondary)
                    }

                    Picker("Orientación", selection: $preferences.orientationMode) {
                        ForEach(OrientationMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Barra de Título Windows PC", isOn: $preferences.showDesktopTitlebar)
                        .tint(discordBlurple)

                    Toggle("Overlay HUD (FPS / RAM / Accesos)", isOn: $preferences.showOverlayHUD)
                        .tint(discordBlurple)

                    Toggle("Mantener pantalla encendida", isOn: $preferences.keepScreenAwake)
                        .tint(discordBlurple)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        shortcutButton(
                            title: "Ctrl+K",
                            subtitle: "Buscador rápido",
                            systemImage: "magnifyingglass"
                        ) {
                            controller.sendShortcut(key: "k", ctrl: true, shift: false, alt: false)
                            closeSheet()
                        }

                        shortcutButton(
                            title: "Esc",
                            subtitle: "Cerrar / Leído",
                            systemImage: "escape"
                        ) {
                            controller.sendShortcut(key: "Escape", ctrl: false, shift: false, alt: false)
                            closeSheet()
                        }

                        shortcutButton(
                            title: "Zoom Auto",
                            subtitle: "Ajustar ancho PC",
                            systemImage: "arrow.up.left.and.arrow.down.right"
                        ) {
                            preferences.scaleMode = .auto
                            controller.applyZoom()
                        }

                        shortcutButton(
                            title: "Recargar",
                            subtitle: "Refrescar vista",
                            systemImage: "arrow.clockwise"
                        ) {
                            controller.reload()
                            closeSheet()
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Identidad PC & Interfaz")
                }
                .listRowBackground(discordSurface)

                // MARK: Shakaz Voice Engine 510k (Sin Límites) & Audio Hook DSP
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Volumen de entrada (Mic · Progresivo)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Text("\(Int(round(liveInputVolPercent)))%")
                                .font(.system(.footnote, design: .monospaced))
                                .fontWeight(.bold)
                                .foregroundColor(liveInputVolPercent <= 0.5 ? discordRed : discordGreen)
                        }

                        Slider(
                            value: Binding(
                                get: { liveInputVolPercent },
                                set: { newVal in
                                    liveInputVolPercent = newVal
                                    controller.pushInputVolumePercent(newVal)
                                }
                            ),
                            in: 0.0 ... 200.0,
                            step: 1.0
                        )
                        .tint(liveInputVolPercent <= 0.5 ? discordRed : discordGreen)

                        Text("Control progresivo real 0%–200% en tiempo real (sincronizado con Discord)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Volumen de voces entrantes (50% – 300%)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Text("\(Int(round(preferences.remoteVoiceBoostPercent)))%")
                                .font(.system(.footnote, design: .monospaced))
                                .fontWeight(.bold)
                                .foregroundColor(preferences.remoteVoiceBoostPercent > 110 ? discordGreen : discordBlurple)
                        }

                        HStack(spacing: 6) {
                            ForEach([100.0, 150.0, 200.0, 300.0], id: \.self) { pct in
                                let selected = abs(preferences.remoteVoiceBoostPercent - pct) < 5.0
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    preferences.remoteVoiceBoostPercent = pct
                                } label: {
                                    Text("\(Int(pct))%")
                                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(selected ? discordGreen : discordDarkBG)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Slider(value: $preferences.remoteVoiceBoostPercent, in: 50.0 ... 300.0, step: 5.0)
                            .tint(discordGreen)

                        Text("100% = audio nativo puro sin eco · sube solo si necesitas amplificar voces bajas")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)

                    Toggle(isOn: $preferences.shakazNativeUDPEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("Motor Shakaz UDP (>0 dB)")
                                    .fontWeight(.semibold)
                                Text(preferences.shakazNativeUDPEnabled ? "UDP ACTIVO" : "SAFARI REAL")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(preferences.shakazNativeUDPEnabled ? discordGreen : discordBlurple)
                                    )
                            }
                            Text(preferences.shakazNativeUDPEnabled
                                ? "Sin límite +30 dB · 510k Stereo (apágalo para hablar normal igual que Safari)"
                                : "Apagado = WebRTC real igual que Safari (Krisp, Eco y Sensibilidad 100% reales)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordGreen)

                    Toggle(isOn: $preferences.voiceX10Enabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("Shakaz Voice Engine 510k")
                                    .fontWeight(.semibold)
                                Text("SIN LÍMITES")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(preferences.voiceX10Enabled ? discordGreen : Color.gray.opacity(0.5))
                                    )
                            }
                            Text("Shakaz ARM64: Opus 192k/ch → 510 kbps Stereo fijo + bypass limitador/AGC")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    if preferences.voiceX10Enabled {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Ganancia Shakaz (1x – 10x)")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Spacer()
                                Text(String(format: "x%.1f (%d%%)", preferences.voiceX10Gain, Int(round(preferences.voiceX10Gain * 100))))
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundColor(preferences.voiceX10Gain >= 8.0 ? discordRed : discordGreen)
                            }

                            HStack(spacing: 6) {
                                ForEach([1.0, 2.0, 5.0, 10.0], id: \.self) { preset in
                                    let selected = abs(preferences.voiceX10Gain - preset) < 0.15
                                    Button {
                                        DiscordUtilsModule.shared.triggerLightHaptic()
                                        preferences.voiceX10Gain = preset
                                    } label: {
                                        Text("x\(Int(preset))")
                                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                            .foregroundColor(.white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                            .background(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .fill(selected ? (preset >= 10.0 ? discordRed : discordBlurple) : discordDarkBG)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Slider(value: $preferences.voiceX10Gain, in: 1.0 ... 10.0, step: 0.5)
                                .tint(preferences.voiceX10Gain >= 8.0 ? discordRed : discordBlurple)
                        }
                        .padding(.vertical, 2)

                        Toggle("510 kbps CBR Stereo (Opus sin DTX)", isOn: $preferences.voiceX10Stereo)
                            .tint(discordBlurple)

                        Toggle("Sin AGC / Sin Limitador (Bypass AEC / NS / AGC)", isOn: $preferences.voiceX10BypassProcessing)
                            .tint(discordBlurple)

                        Toggle("Overdrive Shakaz", isOn: $preferences.voiceX10Overdrive)
                            .tint(discordBlurple)
                    }

                    Toggle(isOn: $preferences.hookEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("Audio Hook DSP (WebKit)")
                                    .fontWeight(.semibold)
                                Text("YETI X")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(preferences.hookEnabled ? discordBlurple : Color.gray.opacity(0.5))
                                    )
                            }
                            Text("Motor de audio en segundo plano · Micrófono (Yeti X) sin ventana visible")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        voiceModule.showSystemMicrophoneModePicker()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: voiceModule.isSystemVoiceIsolationActive ? "waveform.badge.mic" : "mic.badge.plus")
                                .foregroundColor(voiceModule.isSystemVoiceIsolationActive ? discordGreen : .orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Modo Micrófono Apple (Aislamiento de voz)")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                                Text("Estado iOS: \(voiceModule.currentSystemMicModeLabel) · Toca estando en llamada para activar igual que Safari")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Picker("Modo de micrófono iOS", selection: $preferences.callAudioMode) {
                        ForEach(CallAudioMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(preferences.callAudioMode.subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Toggle(isOn: $preferences.krispEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Krisp Voice Isolation")
                            Text(krispModule.activeModeDescription)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    if preferences.krispEnabled {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Noise Gate Krisp")
                                    .font(.subheadline)
                                Spacer()
                                Text("\(Int(round(preferences.krispNoiseGateDB))) dB")
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundColor(discordBlurple)
                            }
                            Slider(value: $preferences.krispNoiseGateDB, in: -70.0 ... -10.0, step: 1.0)
                                .tint(discordBlurple)
                        }
                        .padding(.vertical, 2)
                    }

                    Toggle("Sonidos de PC (Mute / Deafen / Llamada)", isOn: $preferences.soundEffectsEnabled)
                        .tint(discordBlurple)

                    Toggle("Priorizar altavoz cuando no hay audífonos", isOn: $preferences.speakerRoutePreferred)
                        .tint(discordBlurple)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Entrada de micrófono (Bluetooth Hi-Fi Split)")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Picker("Entrada de micrófono", selection: $preferences.audioInputRoute) {
                            ForEach(AudioInputRoute.allCases) { route in
                                Text(route.title).tag(route)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text(preferences.audioInputRoute.subtitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)

                    Picker("Salida de audio", selection: $preferences.audioOutputRoute) {
                        ForEach(AudioOutputRoute.allCases) { route in
                            Text(route.title).tag(route)
                        }
                    }
                    .tint(discordBlurple)

                    Text(preferences.audioOutputRoute.subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(nativeVoice.liveConnected ? discordGreen : (nativeVoice.liveLastError.isEmpty ? Color.orange : discordRed))
                                    .frame(width: 8, height: 8)
                                Text("Shakaz Voice v8 (>0 dBFS UDP)")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(.white)
                                Spacer()
                                Text(nativeVoice.liveConnected ? "ACTIVO" : nativeVoice.liveStage.uppercased())
                                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                                    .foregroundColor(nativeVoice.liveConnected ? discordGreen : .white.opacity(0.8))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill((nativeVoice.liveConnected ? discordGreen : discordBlurple).opacity(0.22))
                                    )
                            }
                            Text(nativeVoice.liveStateLabel)
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(nativeVoice.liveConnected ? discordGreen : .white.opacity(0.75))
                            if nativeVoice.liveConnected {
                                Text(String(format: "TX Peak: %+.1f dBFS · DAVE: %@ · TX %llu / RX %llu paq", nativeVoice.liveTxPeakDb, nativeVoice.liveDaveReady ? "E2EE OK" : "Sync", nativeVoice.liveTxPackets, nativeVoice.liveRxPackets))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.72))
                            } else if !nativeVoice.liveLastError.isEmpty {
                                Text("Diagnóstico: \(nativeVoice.liveLastError)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(discordRed)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(discordDarkBG.opacity(0.85))
                        )

                        HStack(spacing: 8) {
                            Circle()
                                .fill(voiceModule.isCallActive ? discordGreen : Color.secondary.opacity(0.5))
                                .frame(width: 8, height: 8)
                            Text("Salida: \(voiceModule.activeRouteName) · Entrada: \(voiceModule.activeInputRouteName)")
                                .font(.caption)
                                .foregroundColor(voiceModule.isCallActive ? discordGreen : .secondary)
                                .lineLimit(2)
                            Spacer(minLength: 4)
                            if voiceModule.isA2DPSplitActive {
                                Text("A2DP HI-FI")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(discordGreen))
                            }
                        }

                        if voiceModule.nativeMicActive {
                            HStack(spacing: 6) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(voiceModule.nativeMicPacketsSent > 0 ? discordGreen : .orange)
                                Text(
                                    voiceModule.nativeMicPacketsSent > 0
                                    ? String(format: "Mic iPhone (%@) · %.0f dB · %d paq", voiceModule.nativeMicIsolationLabel, voiceModule.nativeMicInputLevelDB, voiceModule.nativeMicPacketsSent)
                                    : "Iniciando puente Mic iPhone..."
                                )
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(voiceModule.nativeMicPacketsSent > 0 ? discordGreen : .orange)
                                Spacer()
                            }
                        }

                        HStack(spacing: 8) {
                            let isA2DPSplitPresetActive =
                                preferences.audioOutputRoute == .bluetoothA2DP
                                && preferences.audioInputRoute == .builtInMic
                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                preferences.applyBluetoothA2DPSplitPreset()
                            } label: {
                                Label("BT Audífonos (48kHz Stereo A2DP) + Mic iPhone", systemImage: "headphones")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(isA2DPSplitPresetActive ? discordGreen : discordBlurple)
                                    )
                            }
                            .buttonStyle(.plain)

                            NativeAudioRoutePickerButton()
                                .frame(width: 38, height: 34)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(discordDarkBG)
                                )
                                .accessibilityLabel("Selector nativo de salida de audio iOS")
                        }

                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.applyBluetoothHFPPreset()
                        } label: {
                            Label("Audífonos Bluetooth (HFP Mic + Audio directo)", systemImage: "mic.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(preferences.audioInputRoute == .bluetoothHFP ? discordGreen : discordDarkBG)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)

                    Toggle("Aislamiento de Voz Limpio (BT A2DP)", isOn: $preferences.btVoiceIsolationEnabled)
                        .tint(discordGreen)
                } header: {
                    Text("Shakaz 510k & Audio Bluetooth Hi-Fi")
                } footer: {
                    Text("Shakaz 510k nativo ARM64 + Aislamiento de Voz Apple VPIO/Neural Engine con mic frontal en horizontal, AGC vocal limpio y Gate sincronizado con tu Sensibilidad de Discord, manteniendo tus audífonos en BT A2DP Stereo Hi-Fi.")
                }
                .listRowBackground(discordSurface)

                // MARK: Rich Presence PC (discord_rpc)
                Section {
                    Toggle("Rich Presence PC activo", isOn: $preferences.rpcEnabled)
                        .tint(discordBlurple)

                    Picker("Tipo de actividad", selection: $preferences.rpcActivityType) {
                        ForEach(RPCActivityType.allCases) { activityType in
                            Text(activityType.title).tag(activityType)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nombre")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("Discord PC", text: $preferences.rpcAppName)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(discordDarkBG)
                            )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Detalles")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("Escritorio nativo en iOS", text: $preferences.rpcDetails)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(discordDarkBG)
                            )
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Estado")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("En línea · Windows Client", text: $preferences.rpcState)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(discordDarkBG)
                            )
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.pushRPCUpdate()
                        rpcFeedback = preferences.rpcEnabled
                            ? "Rich Presence enviado al cliente PC."
                            : "Rich Presence desactivado en el cliente PC."
                    } label: {
                        HStack {
                            Spacer()
                            Label("Aplicar Rich Presence ahora", systemImage: "paperplane.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(discordBlurple)
                        )
                    }
                    .buttonStyle(.plain)

                    if let rpcFeedback {
                        Text(rpcFeedback)
                            .font(.caption)
                            .foregroundColor(discordGreen)
                    }
                } header: {
                    Text("Rich Presence PC (discord_rpc)")
                } footer: {
                    Text("Sincroniza tu estado personalizado (Jugando, Viendo, Escuchando, Compitiendo o Transmitiendo) directamente con el cliente de Discord PC.")
                }
                .listRowBackground(discordSurface)

                // MARK: Clips & Módulos Nativos (discord_clips + Inspector)
                Section {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        clipsModule.toggleRecording()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: clipsModule.isRecording ? "stop.circle.fill" : "record.circle")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(clipsModule.isRecording ? discordRed : discordBlurple)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(clipsModule.isRecording ? "Detener Clip (\(formattedClipDuration))" : "Grabar Clip pantalla completa (sin teclado)")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(clipsModule.isRecording ? discordRed : .white)

                                if !clipsModule.lastStatusMessage.isEmpty {
                                    Text(clipsModule.lastStatusMessage)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                            }

                            Spacer()
                        }
                    }

                    NavigationLink {
                        ModuleInspectorView()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "cpu")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(discordBlurple)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ver los \(max(moduleRegistry.modules.count, 11)) Módulos Nativos")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("Rust Core ARM64 · Prueba de Mic + Krisp · Corrector")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Text("\(moduleRegistry.modules.count)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(discordBlurple.opacity(0.35))
                                )
                        }
                    }
                } header: {
                    Text("Clips & Módulos Nativos (discord_clips)")
                }
                .listRowBackground(discordSurface)

                // MARK: Equicord & Caché (discord_updater)
                Section {
                    Toggle(isOn: $preferences.equicordEnabled) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Inyectar Equicord oficial (Plugins extra)")
                            Text("La calidad de transmisión Go Live ya funciona nativamente sin Equicord · activa esto solo si quieres plugins extra (+160 MB RAM)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    HStack(alignment: .top, spacing: 8) {
                        Text("Estado Equicord")
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text(equicordManager.statusSummary)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }

                    Button {
                        runEquicordOTAUpdate()
                    } label: {
                        HStack {
                            if isUpdatingEquicord || equicordManager.isUpdating {
                                ProgressView()
                                    .tint(discordBlurple)
                                    .padding(.trailing, 4)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .foregroundColor(discordBlurple)
                            }
                            Text((isUpdatingEquicord || equicordManager.isUpdating) ? "Actualizando Equicord (OTA)..." : "Actualizar Equicord (OTA)")
                        }
                    }
                    .disabled(isUpdatingEquicord || equicordManager.isUpdating)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        equicordManager.resetEquicordToBundled()
                        equicordFeedback = "Equicord restaurado a la versión incluida en el IPA."
                        equicordFeedbackIsError = false
                        onRequireWebViewReload()
                    } label: {
                        Label("Restaurar Equicord incluido", systemImage: "arrow.uturn.backward")
                            .foregroundColor(.white.opacity(0.88))
                    }
                    .disabled(isUpdatingEquicord || equicordManager.isUpdating)

                    if let feedback = equicordFeedback {
                        Text(feedback)
                            .font(.caption)
                            .foregroundColor(equicordFeedbackIsError ? discordRed : discordGreen)
                    }

                    HStack(alignment: .top, spacing: 8) {
                        Text("Caché local")
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text(diskCacheSummaryText)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.loadCurrentChannel()
                        closeSheet()
                    } label: {
                        Label("Ir al inicio del canal", systemImage: "house")
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        equicordManager.clearDiskCache()
                        diskCacheSummaryText = equicordManager.diskCacheSummary()
                        controller.clearCacheAndReload()
                        closeSheet()
                    } label: {
                        Label("Limpiar caché (mantiene sesión)", systemImage: "sparkles")
                    }

                    Button(role: .destructive) {
                        DiscordUtilsModule.shared.triggerContextMenuHaptic()
                        preferences.resetDefaults()
                        controller.applyZoom()
                        equicordFeedback = "Ajustes restablecidos a valores predeterminados."
                        equicordFeedbackIsError = false
                    } label: {
                        Label("Restablecer valores predeterminados", systemImage: "trash")
                    }
                } header: {
                    Text("Equicord & Caché (discord_updater)")
                } footer: {
                    Text("Discord PC by lander v12.38.0 Pro")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 8)
                }
                .listRowBackground(discordSurface)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(discordDarkBG)
            .navigationTitle("Discord PC by lander")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(discordDarkBG, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        closeSheet()
                    } label: {
                        HStack(spacing: 4) {
                            Text("Cerrar")
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(discordBlurple)
        .sheet(isPresented: $showThemeStudio) {
            DiscordThemeStudioSheet(preferences: preferences)
        }
        .fileImporter(
            isPresented: $showOTAFileImporter,
            allowedContentTypes: [.javaScript, .sourceCode, .plainText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                _ = try? otaUpdater.importLocalHookJS(from: url)
            case .failure:
                break
            }
        }
        .onDisappear {
            DiscordVoiceModule.shared.setTelemetryUIVisible(false)
            DiscordNativeVoiceEngine.shared.setTelemetryUIVisible(false)
            if draggingZoomW != nil || draggingZoomH != nil {
                let finalW = draggingZoomW ?? (preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom)
                let finalH = draggingZoomH ?? (preferences.scaleMode == .custom ? preferences.customZoomHeight : controller.currentZoomHeight)
                draggingZoomW = nil
                draggingZoomH = nil
                controller.commitZoom(widthZoom: finalW, heightZoom: finalH)
            }
        }
        .onAppear {
            DiscordVoiceModule.shared.setTelemetryUIVisible(true)
            DiscordNativeVoiceEngine.shared.setTelemetryUIVisible(true)
            diskCacheSummaryText = equicordManager.diskCacheSummary()
            rustStats = DiscordRustBridge.shared.engineStats()
            controller.evaluateHookJS("typeof window.__landerDiscordInputVol === 'number' ? Math.round(window.__landerDiscordInputVol * 100) : 100") { raw in
                if let num = raw as? NSNumber {
                    liveInputVolPercent = min(max(num.doubleValue, 0.0), 200.0)
                }
            }
        }
    }

    // MARK: - Subviews & Actions

    private var identityBadgeView: some View {
        let isNativePC = preferences.fullDesktopNativeShim
        let accent: Color = isNativePC ? discordGreen : .orange

        return HStack(spacing: 6) {
            Circle()
                .fill(accent)
                .frame(width: 7, height: 7)
            Text(isNativePC ? "Windows · Discord Client (PC)" : "Windows · Web Fallback")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(isNativePC ? .white.opacity(0.92) : .orange)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule(style: .continuous)
                .fill(accent.opacity(0.16))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(accent.opacity(0.35), lineWidth: 1)
                )
        )
    }

    private func shortcutButton(
        title: String,
        subtitle: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(discordBlurple)
                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                }
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.6))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(discordDarkBG.opacity(0.85))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func runLanderOTACheck(force: Bool) {
        guard !otaUpdater.isChecking else { return }
        DiscordUtilsModule.shared.triggerLightHaptic()
        Task { @MainActor in
            _ = try? await otaUpdater.checkAndApplyOTA(silent: false, forceRedownload: force)
        }
    }

    private func runEquicordOTAUpdate() {
        guard !isUpdatingEquicord else { return }
        DiscordUtilsModule.shared.triggerLightHaptic()
        isUpdatingEquicord = true
        equicordFeedback = nil
        equicordFeedbackIsError = false

        Task { @MainActor in
            do {
                let message = try await equicordManager.updateEquicordFromGitHub()
                equicordFeedback = message
                equicordFeedbackIsError = false
                diskCacheSummaryText = equicordManager.diskCacheSummary()
                onRequireWebViewReload()
            } catch {
                equicordFeedback = "Error al actualizar: \(error.localizedDescription)"
                equicordFeedbackIsError = true
            }
            isUpdatingEquicord = false
        }
    }
}


private struct NativeAudioRoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = false
        picker.tintColor = .white
        picker.activeTintColor = UIColor(red: 88 / 255, green: 101 / 255, blue: 242 / 255, alpha: 1)
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
