import SwiftUI

struct ControlCenterSheet: View {
    @ObservedObject var preferences: DiscordPreferences
    @ObservedObject var store: DiscordClientStore
    @ObservedObject private var voiceModule: DiscordVoiceModule
    @ObservedObject private var krispModule: DiscordKrispModule
    @ObservedObject private var clipsModule: DiscordClipsModule
    @ObservedObject private var moduleRegistry: DiscordModuleRegistry

    @Environment(\.dismiss) private var dismiss

    @State private var rpcFeedback: String? = nil
    @State private var systemFeedback: String? = nil
    @State private var diskCacheSummaryText: String = ""

    private let zoomPresetChips: [Double] = [10, 25, 50, 75, 100, 150, 250, 500]

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordYellow = Color(red: 240 / 255, green: 178 / 255, blue: 50 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)

    @MainActor
    init(
        preferences: DiscordPreferences,
        store: DiscordClientStore
    ) {
        self._preferences = ObservedObject(wrappedValue: preferences)
        self._store = ObservedObject(wrappedValue: store)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
        self._krispModule = ObservedObject(wrappedValue: DiscordKrispModule.shared)
        self._clipsModule = ObservedObject(wrappedValue: DiscordClipsModule.shared)
        self._moduleRegistry = ObservedObject(wrappedValue: DiscordModuleRegistry.shared)
    }

    private var activeModulesCount: Int {
        moduleRegistry.modules.filter { $0.status == .active }.count
    }

    private var formattedClipDuration: String {
        let mins = clipsModule.recordingSeconds / 60
        let secs = clipsModule.recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private var zoomModeLabel: String {
        let pct = Int(round(preferences.zoomPercent))
        if pct < 100 {
            return "Vista escritorio panorámica"
        } else if pct == 100 {
            return "Escala nativa 1:1"
        } else {
            return "Ampliado · Desplazamiento 2D"
        }
    }

    private var connectionColor: Color {
        switch store.connectionState {
        case .connected:
            return discordGreen
        case .connecting, .reconnecting:
            return discordYellow
        case .error:
            return discordRed
        case .disconnected:
            return .secondary
        }
    }

    var body: some View {
        NavigationStack {
            List {
                // MARK: Header v8.0
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(discordBlurple.opacity(0.2))
                                .frame(width: 42, height: 42)
                            Image(systemName: "desktopcomputer")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundColor(discordBlurple)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("Discord PC by lander")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                Text("v8.0")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule(style: .continuous).fill(discordBlurple))
                            }

                            HStack(spacing: 8) {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(connectionColor)
                                        .frame(width: 7, height: 7)
                                    Text(store.connectionState.statusText)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.88))
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(connectionColor.opacity(0.16))
                                )

                                Text("\(activeModulesCount)/\(max(moduleRegistry.modules.count, 10)) módulos")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.72))
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 2)
                }
                .listRowBackground(discordSurface)

                // MARK: Zoom Libre 1% — 500%
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Zoom Libre de Escritorio")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                Text(zoomModeLabel)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Text("\(Int(round(preferences.zoomPercent)))%")
                                .font(.system(size: 22, weight: .heavy, design: .monospaced))
                                .foregroundColor(discordBlurple)
                        }

                        Slider(value: $preferences.zoomPercent, in: 1...500, step: 1)
                            .tint(discordBlurple)

                        HStack {
                            Text("1%")
                                .font(.caption2.monospaced())
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("100%")
                                .font(.caption2.monospaced())
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("500%")
                                .font(.caption2.monospaced())
                                .foregroundColor(.secondary)
                        }

                        // Exact step buttons: -10%, -1%, +1%, +10%
                        HStack(spacing: 8) {
                            zoomStepButton("-10%") { preferences.stepZoom(by: -10) }
                            zoomStepButton("-1%") { preferences.stepZoom(by: -1) }
                            zoomStepButton("+1%") { preferences.stepZoom(by: 1) }
                            zoomStepButton("+10%") { preferences.stepZoom(by: 10) }
                        }

                        // Reset 75% / 100% buttons
                        HStack(spacing: 8) {
                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                preferences.setZoomPercent(75)
                            } label: {
                                Label("Reset 75%", systemImage: "arrow.uturn.backward")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(discordDarkBG)
                                    )
                            }
                            .buttonStyle(.plain)

                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                preferences.setZoomPercent(100)
                            } label: {
                                Label("100% Real", systemImage: "1.magnifyingglass")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(discordBlurple.opacity(0.85))
                                    )
                            }
                            .buttonStyle(.plain)
                        }

                        // Preset chips: 10%, 25%, 50%, 75%, 100%, 150%, 250%, 500%
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4),
                            spacing: 6
                        ) {
                            ForEach(zoomPresetChips, id: \.self) { preset in
                                let isActive = Int(round(preferences.zoomPercent)) == Int(preset)
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
                                    preferences.setZoomPercent(preset)
                                } label: {
                                    Text("\(Int(preset))%")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(isActive ? .white : .white.opacity(0.8))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(isActive ? discordBlurple : discordDarkBG)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                        .stroke(
                                                            isActive ? discordBlurple : Color.white.opacity(0.08),
                                                            lineWidth: 1
                                                        )
                                                )
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Zoom Libre 1% — 500%")
                } footer: {
                    Text("También puedes pellizcar con 2 dedos sobre el escritorio o usar los botones rápidos de la barra superior y la píldora flotante. Por encima del 100% se activa desplazamiento 2D.")
                }
                .listRowBackground(discordSurface)

                // MARK: Motor Rust & Gateway v9
                Section {
                    HStack {
                        Text("Motor nativo")
                            .foregroundColor(.white.opacity(0.82))
                        Spacer()
                        Text("\(store.engineInfo.engine) · \(store.engineInfo.target)")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(discordGreen)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Protocolo")
                            .foregroundColor(.white.opacity(0.82))
                        Spacer()
                        Text(store.engineInfo.protocolName)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Latencia Gateway")
                            .foregroundColor(.white.opacity(0.82))
                        Spacer()
                        Text(store.gatewayPingMs > 0 ? "\(store.gatewayPingMs) ms" : "—")
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundColor(store.gatewayPingMs > 0 && store.gatewayPingMs < 150 ? discordGreen : discordBlurple)
                    }

                    Picker("Canal de lanzamiento", selection: $preferences.releaseChannel) {
                        ForEach(DiscordReleaseChannel.allCases) { channel in
                            Text(channel.title).tag(channel)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Motor Rust & Gateway v9 (0% WebView)")
                }
                .listRowBackground(discordSurface)

                // MARK: Interfaz de Escritorio PC
                Section {
                    Picker("Orientación", selection: $preferences.orientationMode) {
                        ForEach(OrientationMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Barra de Título Windows PC", isOn: $preferences.showDesktopTitlebar)
                        .tint(discordBlurple)

                    Toggle("Lista de Miembros (Columna 4)", isOn: $preferences.showMemberList)
                        .tint(discordBlurple)

                    Toggle("Overlay HUD 120Hz (FPS / RAM / Ping)", isOn: $preferences.showOverlayHUD)
                        .tint(discordBlurple)

                    Toggle("Píldora flotante de Zoom y Controles", isOn: $preferences.showFloatingControlPill)
                        .tint(discordBlurple)

                    Toggle("Modo de mensajes compactos", isOn: $preferences.compactMessages)
                        .tint(discordBlurple)

                    Toggle("Mantener pantalla encendida", isOn: $preferences.keepScreenAwake)
                        .tint(discordBlurple)
                } header: {
                    Text("Interfaz de Escritorio PC")
                }
                .listRowBackground(discordSurface)

                // MARK: Voz & Rust Krisp DSP
                Section {
                    Picker("Modo de micrófono", selection: $preferences.callAudioMode) {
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
                            Text("Krisp Voice Isolation + Rust DSP")
                            Text(krispModule.activeModeDescription)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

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

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Ganancia de micrófono")
                                .font(.subheadline)
                            Spacer()
                            Text("\(Int(round(preferences.micInputGain * 100)))%")
                                .font(.system(.footnote, design: .monospaced))
                                .foregroundColor(discordBlurple)
                        }
                        Slider(value: $preferences.micInputGain, in: 0.25 ... 2.50, step: 0.05)
                            .tint(discordBlurple)
                    }
                    .padding(.vertical, 2)

                    Toggle("Sonidos de PC (Mute / Deafen / Llamada)", isOn: $preferences.soundEffectsEnabled)
                        .tint(discordBlurple)

                    Toggle("Priorizar altavoz en llamadas", isOn: $preferences.speakerRoutePreferred)
                        .tint(discordBlurple)

                    HStack(spacing: 8) {
                        Circle()
                            .fill(voiceModule.isCallActive ? discordGreen : Color.secondary.opacity(0.5))
                            .frame(width: 8, height: 8)
                        Text(voiceModule.isCallActive ? "Voz activa · \(voiceModule.activeRouteName)" : "Audio en espera · \(voiceModule.activeRouteName)")
                            .font(.caption)
                            .foregroundColor(voiceModule.isCallActive ? discordGreen : .secondary)
                    }
                } header: {
                    Text("Voz & Rust Krisp DSP (discord_voice + discord_krisp)")
                }
                .listRowBackground(discordSurface)

                // MARK: Rich Presence PC (Rust Gateway Op 3)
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
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Detalles")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("Cliente Nativo Rust + Swift", text: $preferences.rpcDetails)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Estado")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("En línea · Windows Client", text: $preferences.rpcState)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        store.pushPresenceUpdate()
                        rpcFeedback = preferences.rpcEnabled
                            ? "Rich Presence enviado vía Rust Gateway (Op 3)."
                            : "Rich Presence desactivado en Gateway."
                    } label: {
                        HStack {
                            Spacer()
                            Label("Aplicar Rich Presence ahora", systemImage: "paperplane.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(discordBlurple))
                    }
                    .buttonStyle(.plain)

                    if let rpcFeedback {
                        Text(rpcFeedback)
                            .font(.caption)
                            .foregroundColor(discordGreen)
                    }
                } header: {
                    Text("Rich Presence en vivo (discord_rpc)")
                }
                .listRowBackground(discordSurface)

                // MARK: Clips & Los 10 Módulos Nativos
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
                                Text(clipsModule.isRecording ? "Detener Clip (\(formattedClipDuration))" : "Grabar Clip de pantalla (ReplayKit)")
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
                                Text("Ver los 10 Módulos Nativos (Rust + iOS)")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("Rust Core · WebRTC · Prueba Mic DSP · Corrector")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Text("\(moduleRegistry.modules.count)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule(style: .continuous).fill(discordBlurple.opacity(0.35)))
                        }
                    }
                } header: {
                    Text("Clips & Módulos Nativos (Rust + iOS)")
                }
                .listRowBackground(discordSurface)

                // MARK: Caché, Sesión & Restablecer
                Section {
                    HStack(alignment: .top, spacing: 8) {
                        Text("Caché local de medios")
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text(diskCacheSummaryText)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        DiscordAssetCacheModule.shared.clearDiskCache()
                        diskCacheSummaryText = DiscordAssetCacheModule.shared.diskCacheSummary()
                        systemFeedback = "Caché de medios vaciada correctamente."
                    } label: {
                        Label("Limpiar caché de medios (mantiene sesión)", systemImage: "sparkles")
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerContextMenuHaptic()
                        preferences.resetDefaults()
                        systemFeedback = "Ajustes restablecidos a valores predeterminados (Zoom 75%)."
                    } label: {
                        Label("Restablecer valores predeterminados", systemImage: "arrow.counterclockwise")
                            .foregroundColor(.orange)
                    }

                    if store.isAuthenticated {
                        Button(role: .destructive) {
                            DiscordUtilsModule.shared.triggerContextMenuHaptic()
                            store.logout()
                            dismiss()
                        } label: {
                            Label("Cerrar sesión de Discord", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }

                    if let systemFeedback {
                        Text(systemFeedback)
                            .font(.caption)
                            .foregroundColor(discordGreen)
                    }
                } header: {
                    Text("Caché & Sesión")
                } footer: {
                    Text("Discord PC Native Rust + Swift Client v8.0 · 0% WebView")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 8)
                }
                .listRowBackground(discordSurface)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(discordDarkBG)
            .navigationTitle("Controles Discord PC")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(discordDarkBG, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(discordBlurple)
        .onAppear {
            diskCacheSummaryText = DiscordAssetCacheModule.shared.diskCacheSummary()
        }
    }

    // MARK: - Subviews

    private func zoomStepButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            action()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(discordDarkBG)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }
}
