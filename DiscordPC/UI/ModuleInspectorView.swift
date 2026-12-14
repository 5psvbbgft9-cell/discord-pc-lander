import SwiftUI

struct ModuleInspectorView: View {
    @ObservedObject private var registry: DiscordModuleRegistry
    @ObservedObject private var voiceModule: DiscordVoiceModule
    @ObservedObject private var krispModule: DiscordKrispModule
    @ObservedObject private var updaterModule: DiscordUpdaterModule
    @ObservedObject private var preferences: DiscordPreferences

    @State private var spellcheckInput: String = "discrod"
    @State private var spellcheckIsMisspelled: Bool = true
    @State private var spellcheckSuggestions: [String] = []
    @State private var spellcheckFeedback: String? = nil
    @State private var diskCacheText: String = ""
    @State private var memoryMB: Double = 0

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)

    @MainActor
    init() {
        self._registry = ObservedObject(wrappedValue: DiscordModuleRegistry.shared)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
        self._krispModule = ObservedObject(wrappedValue: DiscordKrispModule.shared)
        self._updaterModule = ObservedObject(wrappedValue: DiscordUpdaterModule.shared)
        self._preferences = ObservedObject(wrappedValue: DiscordPreferences.shared)
    }

    private var activeModuleCount: Int {
        registry.modules.filter { $0.status == .active }.count
    }

    private var normalizedMicLevel: Double {
        // Maps -80 dB ... 0 dB to 0.0 ... 1.0
        let clamped = min(max(Double(voiceModule.currentMicLevelDB), -80.0), 0.0)
        return (clamped + 80.0) / 80.0
    }

    private var normalizedGateThreshold: Double {
        let clamped = min(max(preferences.krispNoiseGateDB, -80.0), 0.0)
        return (clamped + 80.0) / 80.0
    }

    private var gatePassesAudio: Bool {
        krispModule.evaluateGate(levelDB: voiceModule.currentMicLevelDB)
    }

    var body: some View {
        List {
            // MARK: Resumen del Motor Windows PC
            Section {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(discordBlurple.opacity(0.2))
                            .frame(width: 40, height: 40)
                        Image(systemName: "cpu")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(discordBlurple)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text("Arquitectura Modular PC")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)

                            Text("v\(DesktopIdentityScripts.discordDesktopVersion)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule(style: .continuous).fill(discordBlurple))
                        }

                        HStack(spacing: 10) {
                            Label("\(activeModuleCount)/\(registry.modules.count) activos", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(discordGreen)

                            Label(String(format: "%.1f MB RAM", memoryMB), systemImage: "memorychip")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .padding(.vertical, 2)
            }
            .listRowBackground(discordSurface)

            // MARK: Los 10 Módulos Nativos
            Section {
                ForEach(registry.modules) { module in
                    moduleRow(module)
                }
            } header: {
                Text("Módulos Nativos de Discord PC (\(registry.modules.count))")
            } footer: {
                Text("Cada módulo Windows (.node / DLL) de Discord Desktop está respaldado directamente por su framework nativo en iOS.")
            }
            .listRowBackground(discordSurface)

            // MARK: Prueba de Micrófono + Krisp Noise Gate en vivo
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Prueba de Micrófono + Krisp")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Ruta: \(voiceModule.activeRouteName) · \(krispModule.activeModeDescription)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        if voiceModule.isMicTestActive {
                            voiceModule.stopMicLevelTest()
                        } else {
                            voiceModule.startMicLevelTest()
                        }
                    } label: {
                        Text(voiceModule.isMicTestActive ? "Detener" : "Probar Mic")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(voiceModule.isMicTestActive ? discordRed : discordBlurple)
                            )
                    }
                    .buttonStyle(.plain)
                }

                // Live dB meter bar + Krisp threshold line
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(String(format: "Nivel: %.1f dB", voiceModule.currentMicLevelDB))
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.9))

                        Spacer()

                        HStack(spacing: 5) {
                            Circle()
                                .fill(voiceModule.isMicTestActive ? (gatePassesAudio ? discordGreen : Color.orange) : Color.gray)
                                .frame(width: 7, height: 7)
                            Text(
                                !voiceModule.isMicTestActive
                                    ? "En espera"
                                    : (gatePassesAudio ? "Voz transmitida (Pasa Gate)" : "Ruido bloqueado (Krisp)")
                            )
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(
                                !voiceModule.isMicTestActive
                                    ? .secondary
                                    : (gatePassesAudio ? discordGreen : Color.orange)
                            )
                        }
                    }

                    GeometryReader { geo in
                        let barWidth = max(geo.size.width, 1)
                        let fillWidth = barWidth * normalizedMicLevel
                        let gateX = barWidth * normalizedGateThreshold

                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(discordDarkBG)

                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [discordBlurple, discordGreen],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, min(fillWidth, barWidth)))
                                .opacity(voiceModule.isMicTestActive ? 1.0 : 0.25)

                            // Krisp Noise Gate threshold marker
                            Rectangle()
                                .fill(Color.orange)
                                .frame(width: 2, height: 18)
                                .offset(x: max(0, min(gateX - 1, barWidth - 2)))
                        }
                    }
                    .frame(height: 14)

                    HStack {
                        Text("-80 dB")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("Gate Krisp: \(Int(preferences.krispNoiseGateDB)) dB")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.orange)
                        Spacer()
                        Text("0 dB")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 10) {
                    Text("Probar SFX:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    sfxMiniButton("Mute", effect: .mute)
                    sfxMiniButton("Unmute", effect: .unmute)
                    sfxMiniButton("Join", effect: .callJoin)
                }
            } header: {
                Text("Prueba de Micrófono + Krisp Noise Gate")
            } footer: {
                Text("La línea naranja marca el umbral de Krisp Noise Gate (\(Int(preferences.krispNoiseGateDB)) dB). Voz sobre ese umbral pasa limpia al canal.")
            }
            .listRowBackground(discordSurface)

            // MARK: Probador de Corrector Ortográfico (UITextChecker)
            Section {
                HStack(spacing: 8) {
                    TextField("Escribe una palabra...", text: $spellcheckInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(size: 14, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(discordDarkBG)
                        )
                        .onChange(of: spellcheckInput) { _, _ in
                            evaluateSpellcheck()
                        }

                    Button("Comprobar") {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        evaluateSpellcheck()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(discordBlurple)
                }

                HStack {
                    Text("Resultado")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    if spellcheckInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Sin texto")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text(spellcheckIsMisspelled ? "Error ortográfico" : "Palabra correcta")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(spellcheckIsMisspelled ? .orange : discordGreen)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill((spellcheckIsMisspelled ? Color.orange : discordGreen).opacity(0.18))
                            )
                    }
                }

                if !spellcheckSuggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sugerencias UITextChecker:")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(spellcheckSuggestions.prefix(6), id: \.self) { suggestion in
                                    Button {
                                        DiscordUtilsModule.shared.triggerLightHaptic()
                                        spellcheckInput = suggestion
                                        evaluateSpellcheck()
                                    } label: {
                                        Text(suggestion)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(
                                                Capsule(style: .continuous)
                                                    .fill(discordBlurple.opacity(0.28))
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                if spellcheckIsMisspelled && !spellcheckInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        let word = spellcheckInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        DiscordSpellcheckModule.shared.learnWord(word)
                        spellcheckFeedback = "'\(word)' añadida al diccionario nativo de iOS."
                        evaluateSpellcheck()
                    } label: {
                        Label("Aprender palabra en el diccionario", systemImage: "plus.circle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(discordBlurple)
                    }
                }

                if let feedback = spellcheckFeedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundColor(discordGreen)
                }

                HStack {
                    Text("Idiomas disponibles")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(DiscordSpellcheckModule.shared.availableLanguages().count) diccionarios")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            } header: {
                Text("Corrector Ortográfico Nativo (discord_spellcheck)")
            }
            .listRowBackground(discordSurface)

            // MARK: Caché local (discord_updater)
            Section {
                HStack(alignment: .top, spacing: 8) {
                    Text("Caché local")
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text(diskCacheText)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.trailing)
                }

                HStack(alignment: .top, spacing: 8) {
                    Text("Equicord OTA")
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text(updaterModule.statusSummary)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.trailing)
                }

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    updaterModule.clearDiskCache()
                    refreshDiagnostics()
                } label: {
                    Label("Vaciar caché de disco (URLCache + temporales)", systemImage: "trash")
                        .foregroundColor(.orange)
                }
            } header: {
                Text("Caché y Actualizador (discord_updater)")
            }
            .listRowBackground(discordSurface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(discordDarkBG)
        .navigationTitle("Módulos Nativos (10)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(discordDarkBG, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear {
            refreshDiagnostics()
            evaluateSpellcheck()
        }
        .onDisappear {
            if voiceModule.isMicTestActive {
                voiceModule.stopMicLevelTest()
            }
        }
    }

    // MARK: - Subviews & Helpers

    private func moduleRow(_ module: DiscordModuleInfo) -> some View {
        let badgeColor: Color
        switch module.status {
        case .active:
            badgeColor = discordGreen
        case .standby:
            badgeColor = discordBlurple
        case .unavailable:
            badgeColor = discordRed
        }

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(module.id)
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)

                        Text("v\(module.version)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                    }

                    Text(module.displayName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.82))
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Circle()
                        .fill(badgeColor)
                        .frame(width: 6, height: 6)
                    Text(module.status.rawValue)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(badgeColor)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule(style: .continuous)
                        .fill(badgeColor.opacity(0.16))
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(badgeColor.opacity(0.32), lineWidth: 1)
                        )
                )
            }

            HStack(spacing: 6) {
                Text(module.windowsBinary)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.75))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(discordDarkBG)
                    )

                Image(systemName: "arrow.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(discordBlurple)

                Text(module.iosFramework)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(discordBlurple)
                    .lineLimit(1)
            }

            if !module.detail.isEmpty {
                Text(module.detail)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 3)
    }

    private func sfxMiniButton(_ title: String, effect: DiscordSoundEffect) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            voiceModule.playSoundEffect(effect)
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.9))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(discordDarkBG)
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }

    private func evaluateSpellcheck() {
        let trimmed = spellcheckInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            spellcheckIsMisspelled = false
            spellcheckSuggestions = []
            return
        }
        spellcheckIsMisspelled = DiscordSpellcheckModule.shared.isMisspelled(trimmed)
        spellcheckSuggestions = spellcheckIsMisspelled
            ? DiscordSpellcheckModule.shared.suggestions(for: trimmed)
            : []
    }

    private func refreshDiagnostics() {
        diskCacheText = updaterModule.diskCacheSummary()
        memoryMB = DiscordUtilsModule.shared.currentMemoryUsageMB()
    }
}
