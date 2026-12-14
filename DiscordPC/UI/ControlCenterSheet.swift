import SwiftUI

struct ControlCenterSheet: View {
    @ObservedObject var preferences: DiscordPreferences
    @ObservedObject var controller: DesktopWebController
    @ObservedObject private var voiceModule: DiscordVoiceModule
    @ObservedObject private var krispModule: DiscordKrispModule
    @ObservedObject private var clipsModule: DiscordClipsModule
    @ObservedObject private var equicordManager: DiscordUpdaterModule
    @ObservedObject private var moduleRegistry: DiscordModuleRegistry

    let onRequireWebViewReload: () -> Void

    @MainActor
    init(
        preferences: DiscordPreferences,
        controller: DesktopWebController,
        onRequireWebViewReload: @escaping () -> Void
    ) {
        self._preferences = ObservedObject(wrappedValue: preferences)
        self._controller = ObservedObject(wrappedValue: controller)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
        self._krispModule = ObservedObject(wrappedValue: DiscordKrispModule.shared)
        self._clipsModule = ObservedObject(wrappedValue: DiscordClipsModule.shared)
        self._equicordManager = ObservedObject(wrappedValue: DiscordUpdaterModule.shared)
        self._moduleRegistry = ObservedObject(wrappedValue: DiscordModuleRegistry.shared)
        self.onRequireWebViewReload = onRequireWebViewReload
    }

    @Environment(\.dismiss) private var dismiss

    @State private var isUpdatingEquicord: Bool = false
    @State private var equicordFeedback: String? = nil
    @State private var equicordFeedbackIsError: Bool = false
    @State private var rpcFeedback: String? = nil
    @State private var diskCacheSummaryText: String = ""
    @State private var rustStats: RustEngineStats = DiscordRustBridge.shared.engineStats()

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)
    private let zoomPresets: [Int] = [25, 35, 45, 60, 75, 100, 150, 250, 500]
    private let monitorPresets: [(label: String, width: Double)] = [
        ("HD 720p", 1280),
        ("Full HD", 1920),
        ("2K QHD", 2560),
        ("4K UHD", 3400)
    ]

    private var liveZoomBinding: Binding<Double> {
        Binding(
            get: {
                preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom
            },
            set: { newValue in
                let clamped = min(max(newValue, 0.01), 5.00)
                if preferences.scaleMode != .custom {
                    preferences.scaleMode = .custom
                }
                preferences.customZoom = clamped
                controller.applyZoom()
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

    var body: some View {
        NavigationStack {
            List {
                // MARK: Header v9.0 Equibop iOS Port (Rust Core + WebRTC M159)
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
                                Text("v9.5 Hook")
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
                        Text("Motor ARM64 Rust + WebRTC M159")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text("v\(rustStats.version) · \(rustStats.arch) · arRPC :\(rustStats.arrpcPort > 0 ? Int(rustStats.arrpcPort) : 6463)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(discordGreen)
                    }
                }
                .listRowBackground(discordSurface)

                // MARK: Identidad PC & Zoom 1%-500%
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

                    Picker("Escala de escritorio", selection: $preferences.scaleMode) {
                        ForEach(ScaleMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Monitor Virtual y Zoom (1% – 500%)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Text("\(controller.effectiveDesktopWidth)×\(controller.effectiveDesktopHeight) · \(Int(round(liveZoomBinding.wrappedValue * 100)))%")
                                .font(.system(.footnote, design: .monospaced))
                                .foregroundColor(discordGreen)
                        }

                        HStack(spacing: 6) {
                            ForEach(monitorPresets, id: \.label) { preset in
                                let isNear = abs(controller.effectiveDesktopWidth - Int(preset.width)) < 90
                                Button {
                                    DiscordUtilsModule.shared.triggerLightHaptic()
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
                        }

                        HStack(spacing: 10) {
                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                let next = min(max(liveZoomBinding.wrappedValue - 0.05, 0.01), 5.00)
                                preferences.scaleMode = .custom
                                preferences.customZoom = next
                                controller.applyZoom()
                            } label: {
                                Text("-5%")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(discordDarkBG))
                            }
                            .buttonStyle(.plain)

                            Slider(value: liveZoomBinding, in: 0.01...5.00, step: 0.01)
                                .tint(discordBlurple)

                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                let next = min(max(liveZoomBinding.wrappedValue + 0.05, 0.01), 5.00)
                                preferences.scaleMode = .custom
                                preferences.customZoom = next
                                controller.applyZoom()
                            } label: {
                                Text("+5%")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(discordDarkBG))
                            }
                            .buttonStyle(.plain)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(zoomPresets, id: \.self) { pct in
                                    let isSelected = preferences.scaleMode == .custom
                                        && Int(round(preferences.customZoom * 100)) == pct
                                    Button {
                                        DiscordUtilsModule.shared.triggerLightHaptic()
                                        preferences.scaleMode = .custom
                                        preferences.customZoom = Double(pct) / 100.0
                                        controller.applyZoom()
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
                            Text(preferences.scaleMode.subtitle)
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

                    Toggle("Barra flotante de Zoom y Controles", isOn: $preferences.showFloatingControlPill)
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
                            dismiss()
                        }

                        shortcutButton(
                            title: "Esc",
                            subtitle: "Cerrar / Leído",
                            systemImage: "escape"
                        ) {
                            controller.sendShortcut(key: "Escape", ctrl: false, shift: false, alt: false)
                            dismiss()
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
                            dismiss()
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Identidad PC & Zoom 1%–500%")
                } footer: {
                    Text("Motor Rust ARM64 Anti-Jetsam + Voz DAVE E2EE + Transmisión sin teclado. Toca con 3 dedos (1 toque) o 2 dedos (doble toque) para mostrar u ocultar la barra de zoom, o usa el botón de zoom en la barra PC superior.")
                }
                .listRowBackground(discordSurface)

                // MARK: Audio Hook (Safari WebKit) & Modo Stream + Voice Modules x10b
                Section {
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
                            Text("Hook adaptado a WebKit iOS · Micrófono (Yeti X) + Control de entrada sin cortes")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    if preferences.hookEnabled {
                        Toggle("Mostrar ventana del Hook en pantalla", isOn: $preferences.hookVisible)
                            .tint(discordBlurple)

                        Toggle(isOn: $preferences.streamProofMode) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Modo Stream (Oculto en Transmisión y Grabación)")
                                Text(controller.isStreamStealthActive
                                     ? "Ocultando Hook automáticamente (captura detectada)"
                                     : "Invisible al transmitir Go Live o grabar pantalla en iOS")
                                    .font(.caption)
                                    .foregroundColor(controller.isStreamStealthActive ? discordGreen : .secondary)
                            }
                        }
                        .tint(discordBlurple)
                    }

                    Toggle(isOn: $preferences.voiceX10Enabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("Voice Modules x10b")
                                    .fontWeight(.semibold)
                                Text("ACTIVO")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(preferences.voiceX10Enabled ? discordGreen : Color.gray.opacity(0.5))
                                    )
                            }
                            Text("Ganancia real hasta x10 + Opus Stereo 510kbps sincronizado con el Hook")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(discordBlurple)

                    if preferences.voiceX10Enabled {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Potencia del módulo x10b")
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

                        Toggle("Opus Stereo 510 kbps (CBR · Sin DTX)", isOn: $preferences.voiceX10Stereo)
                            .tint(discordBlurple)

                        Toggle("Bypass AEC / NS / AGC (Raw sin limitador)", isOn: $preferences.voiceX10BypassProcessing)
                            .tint(discordBlurple)

                        Toggle("Saturación Overdrive x10b", isOn: $preferences.voiceX10Overdrive)
                            .tint(discordBlurple)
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

                    Toggle("Priorizar altavoz en llamadas", isOn: $preferences.speakerRoutePreferred)
                        .tint(discordBlurple)

                    HStack(spacing: 8) {
                        Circle()
                            .fill(voiceModule.isCallActive ? discordGreen : Color.secondary.opacity(0.5))
                            .frame(width: 8, height: 8)
                        Text(voiceModule.isCallActive ? "Voz activa · \(voiceModule.activeRouteName)" : "Voice x10b listo · \(voiceModule.activeRouteName)")
                            .font(.caption)
                            .foregroundColor(voiceModule.isCallActive ? discordGreen : .secondary)
                    }
                } header: {
                    Text("Voice Modules x10b (discord_voice x10b + Krisp)")
                } footer: {
                    Text("Reemplazado con el motor nativo iOS del paquete あくびしたモジュール x10b: amplificación real hasta x10 en vivo, Opus Stereo 510 kbps y modo Raw sin limitador de iOS.")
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
                            Text("Inyectar Equicord oficial")
                            Text("Plugins oficiales (380+), temas y QuickCSS inyectados al arrancar")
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
                        dismiss()
                    } label: {
                        Label("Ir al inicio del canal", systemImage: "house")
                    }

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        equicordManager.clearDiskCache()
                        diskCacheSummaryText = equicordManager.diskCacheSummary()
                        controller.clearCacheAndReload()
                        dismiss()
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
                    Text("Discord PC by lander v9.5 · Audio Hook + Modo Stream + Voice x10b + Anti-Jetsam")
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
            diskCacheSummaryText = equicordManager.diskCacheSummary()
            rustStats = DiscordRustBridge.shared.engineStats()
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
