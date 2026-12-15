import SwiftUI
import UniformTypeIdentifiers

// MARK: - Hook Bridge State Models

private struct HookBridgeState: Decodable {
    var powerModule: String = "OFF"
    var modVol: Double = 100
    var loudMax: Bool = false
    var loudDrive: Double = 80
    var loudPres: Double = 8
    var loudHP: Double = 150
    var gain: Double = 0
    var useOverMode: Bool = false
    var useBlazin: Bool = false
    var useSweetChain: Bool = false
    var antiOvertalk: Bool = false
    var aoDrive: Double = 18
    var aoCut: Double = 6
    var aoSide: Double = 1.0
    var outputRouting: String = "Stereo"
    var micHaas: Double = 0
    var micQuickHaas: Double = 0
    var micWider: Double = 0
    var micInHeadPan: Double = 0
    var micAutoInHead: Bool = false
    var micPosX: Double = 0
    var micPosY: Double = 0
    var micPosZ: Double = 0
    var micAutoPan: Bool = false
    var micAutoDodge: Bool = false
    var eqProOn: Bool = false
    var eqProHP: Double = 75
    var eqProSub: Double = 0
    var eqProBody: Double = 0
    var eqProMud: Double = 0
    var eqProMid: Double = 0
    var eqProPres: Double = 0
    var eqProDeEss: Double = 0
    var eqProAir: Double = 0
    var micPitch: Double = 0
    var autotune: Double = 0
    var micReverb: Bool = false
    var micReverbVol: Double = 0.6
    var micReverbDecay: Double = 0.4
    var krystalEnabled: Bool = false
    var krystalDrive: Double = 0
    var krystalMix: Double = 0
    var selfMonitor: Bool = false
    var selfMonitorVol: Double = 1.0
    var mp3Vol: Double = 3.0
    var mp3DbBoost: Double = 0
    var muteMicOnMp3: Bool = false
    var autoStopMp3OnMute: Bool = false
    var micYetiClassic: Bool = false
    var bitrate: Double = 510000
    var opusFEC: Bool = false
    var opusDTX: Bool = false
    var opusComplexity: Double = 10
    var rrnoise: Double = 0
    var isMp3Playing: Bool = false
    var mp3FileName: String = ""
    var ctxState: String = "idle"
    var netStatus: String = "idle"
    var netDetail: String = "Esperando llamada"
    var txDb: Double = -60
    var txPeak: Double = 0
    var discordInputVol: Double = 1.0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        powerModule = (try? c.decode(String.self, forKey: .powerModule)) ?? "OFF"
        modVol = (try? c.decode(Double.self, forKey: .modVol)) ?? 100
        loudMax = (try? c.decode(Bool.self, forKey: .loudMax)) ?? false
        loudDrive = (try? c.decode(Double.self, forKey: .loudDrive)) ?? 80
        loudPres = (try? c.decode(Double.self, forKey: .loudPres)) ?? 8
        loudHP = (try? c.decode(Double.self, forKey: .loudHP)) ?? 150
        gain = (try? c.decode(Double.self, forKey: .gain)) ?? 0
        useOverMode = (try? c.decode(Bool.self, forKey: .useOverMode)) ?? false
        useBlazin = (try? c.decode(Bool.self, forKey: .useBlazin)) ?? false
        useSweetChain = (try? c.decode(Bool.self, forKey: .useSweetChain)) ?? false
        antiOvertalk = (try? c.decode(Bool.self, forKey: .antiOvertalk)) ?? false
        aoDrive = (try? c.decode(Double.self, forKey: .aoDrive)) ?? 18
        aoCut = (try? c.decode(Double.self, forKey: .aoCut)) ?? 6
        aoSide = (try? c.decode(Double.self, forKey: .aoSide)) ?? 1.0
        outputRouting = (try? c.decode(String.self, forKey: .outputRouting)) ?? "Stereo"
        micHaas = (try? c.decode(Double.self, forKey: .micHaas)) ?? 0
        micQuickHaas = (try? c.decode(Double.self, forKey: .micQuickHaas)) ?? 0
        micWider = (try? c.decode(Double.self, forKey: .micWider)) ?? 0
        micInHeadPan = (try? c.decode(Double.self, forKey: .micInHeadPan)) ?? 0
        micAutoInHead = (try? c.decode(Bool.self, forKey: .micAutoInHead)) ?? false
        micPosX = (try? c.decode(Double.self, forKey: .micPosX)) ?? 0
        micPosY = (try? c.decode(Double.self, forKey: .micPosY)) ?? 0
        micPosZ = (try? c.decode(Double.self, forKey: .micPosZ)) ?? 0
        micAutoPan = (try? c.decode(Bool.self, forKey: .micAutoPan)) ?? false
        micAutoDodge = (try? c.decode(Bool.self, forKey: .micAutoDodge)) ?? false
        eqProOn = (try? c.decode(Bool.self, forKey: .eqProOn)) ?? false
        eqProHP = (try? c.decode(Double.self, forKey: .eqProHP)) ?? 75
        eqProSub = (try? c.decode(Double.self, forKey: .eqProSub)) ?? 0
        eqProBody = (try? c.decode(Double.self, forKey: .eqProBody)) ?? 0
        eqProMud = (try? c.decode(Double.self, forKey: .eqProMud)) ?? 0
        eqProMid = (try? c.decode(Double.self, forKey: .eqProMid)) ?? 0
        eqProPres = (try? c.decode(Double.self, forKey: .eqProPres)) ?? 0
        eqProDeEss = (try? c.decode(Double.self, forKey: .eqProDeEss)) ?? 0
        eqProAir = (try? c.decode(Double.self, forKey: .eqProAir)) ?? 0
        micPitch = (try? c.decode(Double.self, forKey: .micPitch)) ?? 0
        autotune = (try? c.decode(Double.self, forKey: .autotune)) ?? 0
        micReverb = (try? c.decode(Bool.self, forKey: .micReverb)) ?? false
        micReverbVol = (try? c.decode(Double.self, forKey: .micReverbVol)) ?? 0.6
        micReverbDecay = (try? c.decode(Double.self, forKey: .micReverbDecay)) ?? 0.4
        krystalEnabled = (try? c.decode(Bool.self, forKey: .krystalEnabled)) ?? false
        krystalDrive = (try? c.decode(Double.self, forKey: .krystalDrive)) ?? 0
        krystalMix = (try? c.decode(Double.self, forKey: .krystalMix)) ?? 0
        selfMonitor = (try? c.decode(Bool.self, forKey: .selfMonitor)) ?? false
        selfMonitorVol = (try? c.decode(Double.self, forKey: .selfMonitorVol)) ?? 1.0
        mp3Vol = (try? c.decode(Double.self, forKey: .mp3Vol)) ?? 3.0
        mp3DbBoost = (try? c.decode(Double.self, forKey: .mp3DbBoost)) ?? 0
        muteMicOnMp3 = (try? c.decode(Bool.self, forKey: .muteMicOnMp3)) ?? false
        autoStopMp3OnMute = (try? c.decode(Bool.self, forKey: .autoStopMp3OnMute)) ?? false
        micYetiClassic = (try? c.decode(Bool.self, forKey: .micYetiClassic)) ?? false
        bitrate = (try? c.decode(Double.self, forKey: .bitrate)) ?? 510000
        opusFEC = (try? c.decode(Bool.self, forKey: .opusFEC)) ?? false
        opusDTX = (try? c.decode(Bool.self, forKey: .opusDTX)) ?? false
        opusComplexity = (try? c.decode(Double.self, forKey: .opusComplexity)) ?? 10
        rrnoise = (try? c.decode(Double.self, forKey: .rrnoise)) ?? 0
        isMp3Playing = (try? c.decode(Bool.self, forKey: .isMp3Playing)) ?? false
        mp3FileName = (try? c.decode(String.self, forKey: .mp3FileName)) ?? ""
        ctxState = (try? c.decode(String.self, forKey: .ctxState)) ?? "idle"
        netStatus = (try? c.decode(String.self, forKey: .netStatus)) ?? "idle"
        netDetail = (try? c.decode(String.self, forKey: .netDetail)) ?? "Esperando llamada"
        txDb = (try? c.decode(Double.self, forKey: .txDb)) ?? -60
        txPeak = (try? c.decode(Double.self, forKey: .txPeak)) ?? 0
        discordInputVol = (try? c.decode(Double.self, forKey: .discordInputVol)) ?? 1.0
    }

    private enum CodingKeys: String, CodingKey {
        case powerModule, modVol, loudMax, loudDrive, loudPres, loudHP, gain
        case useOverMode, useBlazin, useSweetChain, antiOvertalk, aoDrive, aoCut, aoSide
        case outputRouting, micHaas, micQuickHaas, micWider, micInHeadPan, micAutoInHead
        case micPosX, micPosY, micPosZ, micAutoPan, micAutoDodge
        case eqProOn, eqProHP, eqProSub, eqProBody, eqProMud, eqProMid, eqProPres, eqProDeEss, eqProAir
        case micPitch, autotune, micReverb, micReverbVol, micReverbDecay
        case krystalEnabled, krystalDrive, krystalMix, selfMonitor, selfMonitorVol
        case mp3Vol, mp3DbBoost, muteMicOnMp3, autoStopMp3OnMute, micYetiClassic
        case bitrate, opusFEC, opusDTX, opusComplexity, rrnoise
        case isMp3Playing, mp3FileName, ctxState, netStatus, netDetail, txDb, txPeak, discordInputVol
    }
}

private struct HookMeterSnapshot: Decodable {
    var txDb: Double = -60
    var txPeak: Double = 0
    var ctxState: String = "idle"
    var netStatus: String = "idle"
    var netDetail: String = "Esperando llamada"
    var isMp3Playing: Bool = false
    var mp3FileName: String = ""
}

private enum HookPanelTab: String, CaseIterable, Identifiable {
    case saturar = "Saturar"
    case stereo = "Stereo"
    case voz = "Voz"
    case mp3 = "MP3"
    case estilo = "Estilo"
    case radar = "Radar"
    case confi = "Confi"

    var id: String { rawValue }
}

// MARK: - Hardware-Invisible Native SwiftUI Hook Panel ("by lander")

/// Native SwiftUI recreation of the "by lander" Audio DSP Hook panel, hosted inside
/// `SecureStealthOverlay` so it is 100% invisible in screenshots, screen recordings,
/// AirPlay, ReplayKit, and Discord Go Live streams — visible and interactive ONLY to the user.
struct StealthHookPanelView: View {
    @ObservedObject var controller: DesktopWebController
    @ObservedObject var preferences: DiscordPreferences
    @ObservedObject private var voiceModule: DiscordVoiceModule

    @State private var isExpanded: Bool = true
    @State private var selectedTab: HookPanelTab = .saturar
    @State private var state = HookBridgeState()
    @State private var panelOpacity: Double = 0.96
    @State private var panelOffset: CGSize = CGSize(width: 14, height: 54)
    @GestureState private var dragDelta: CGSize = .zero
    @State private var showMp3Importer: Bool = false
    @State private var mp3StatusMessage: String? = nil

    private let panelBG = Color(red: 17 / 255, green: 18 / 255, blue: 22 / 255)
    private let cardBG = Color(red: 26 / 255, green: 28 / 255, blue: 34 / 255)
    private let accentBlue = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let accentGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let accentRed = Color(red: 237 / 255, green: 66 / 255, blue: 69 / 255)
    private let accentAmber = Color(red: 240 / 255, green: 178 / 255, blue: 50 / 255)

    @MainActor
    init(controller: DesktopWebController, preferences: DiscordPreferences) {
        self.controller = controller
        self.preferences = preferences
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
    }

    var body: some View {
        GeometryReader { geo in
            let maxW = min(CGFloat(352), max(280, geo.size.width - 20))
            let maxH = min(CGFloat(472), max(320, geo.size.height - 96))
            let currentW: CGFloat = isExpanded ? maxW : 138
            let currentH: CGFloat = isExpanded ? maxH : 34

            let clampedX = clamp(
                panelOffset.width + dragDelta.width,
                min: 8,
                max: max(8, geo.size.width - currentW - 8)
            )
            let clampedY = clamp(
                panelOffset.height + dragDelta.height,
                min: max(geo.safeAreaInsets.top + 4, 28),
                max: max(28, geo.size.height - currentH - max(geo.safeAreaInsets.bottom, 12))
            )
            let liveOffset = CGSize(width: clampedX, height: clampedY)

            Group {
                if isExpanded {
                    expandedPanel(width: maxW, height: maxH, geo: geo)
                } else {
                    minimizedChip(geo: geo)
                }
            }
            .stealthInteractiveHitArea(offset: liveOffset)
            .offset(x: liveOffset.width, y: liveOffset.height)
            .animation(.easeOut(duration: 0.16), value: isExpanded)
        }
        .onAppear {
            syncFullStateFromBridge()
        }
        .task(id: isExpanded) {
            guard isExpanded else { return }
            syncFullStateFromBridge()
            while !Task.isCancelled && isExpanded {
                try? await Task.sleep(nanoseconds: 280_000_000)
                if Task.isCancelled || !isExpanded { break }
                pollMeterFromBridge()
            }
        }
        .fileImporter(
            isPresented: $showMp3Importer,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        ) { result in
            handleMp3Import(result)
        }
    }

    // MARK: - Minimized Chip

    private func minimizedChip(geo: GeometryProxy) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(state.powerModule != "OFF" ? accentRed : accentGreen)
                .frame(width: 7, height: 7)

            Text("by lander")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)

            if state.powerModule != "OFF" {
                Text(state.powerModule.uppercased())
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(accentRed))
            } else {
                Image(systemName: "eye.slash.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(accentGreen)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(panelBG.opacity(panelOpacity))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(accentBlue.opacity(0.65), lineWidth: 1.1)
                )
        )
        .shadow(color: .black.opacity(0.55), radius: 10, x: 0, y: 4)
        .onTapGesture {
            DiscordUtilsModule.shared.triggerLightHaptic()
            isExpanded = true
        }
        .gesture(dragGesture(geo: geo, width: 138, height: 34))
    }

    // MARK: - Expanded Window

    private func expandedPanel(width: CGFloat, height: CGFloat, geo: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            // Draggable Header Bar
            HStack(spacing: 7) {
                Image(systemName: "waveform.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(accentBlue)

                Text("by lander")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(.white)

                HStack(spacing: 3) {
                    Image(systemName: "eye.slash.fill")
                        .font(.system(size: 8, weight: .bold))
                    Text("STREAM")
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                }
                .foregroundColor(accentGreen)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(accentGreen.opacity(0.16)))

                Spacer(minLength: 4)

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    isExpanded = false
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 24, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    preferences.hookVisible = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 24, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6).fill(accentRed.opacity(0.28)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.black.opacity(0.32))
            .contentShape(Rectangle())
            .gesture(dragGesture(geo: geo, width: width, height: height))

            // 7 Tabs Bar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(HookPanelTab.allCases) { tab in
                        let active = selectedTab == tab
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            selectedTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(active ? .white : .white.opacity(0.68))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? accentBlue : Color.white.opacity(0.06))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .background(Color.black.opacity(0.18))

            Divider().background(Color.white.opacity(0.08))

            // Tab Content
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 9) {
                    switch selectedTab {
                    case .saturar:
                        saturarTab
                    case .stereo:
                        stereoTab
                    case .voz:
                        vozTab
                    case .mp3:
                        mp3Tab
                    case .estilo:
                        estiloTab
                    case .radar:
                        radarTab
                    case .confi:
                        confiTab
                    }
                }
                .padding(10)
            }

            Divider().background(Color.white.opacity(0.08))

            // Bottom Live TX Meter + Discord Input Volume Readout
            bottomMeterBar
        }
        .frame(width: width, height: height)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(panelBG.opacity(panelOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.62), radius: 18, x: 0, y: 8)
    }

    // MARK: - Tabs

    private var saturarTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "MÓDULOS DE POTENCIA (HOOK)") {
                HStack(spacing: 5) {
                    ForEach(["OFF", "x2", "x10", "x24"], id: \.self) { mod in
                        let active = state.powerModule == mod
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            state.powerModule = mod
                            sendPowerModule(mod)
                        } label: {
                            Text(mod.uppercased())
                                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? (mod == "OFF" ? accentGreen : accentRed) : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                paramSlider(
                    title: "Volumen Módulo",
                    value: binding(\.modVol, key: "modVol"),
                    range: 0 ... 250,
                    step: 5,
                    unit: "%"
                )
            }

            sectionCard(title: "SATURACIÓN & LOUDNESS") {
                paramToggle(title: "LOUD MAX", value: binding(\.loudMax, key: "loudMax"))
                if state.loudMax {
                    paramSlider(title: "Loud Drive", value: binding(\.loudDrive, key: "loudDrive"), range: 0 ... 100, step: 1, unit: "%")
                    paramSlider(title: "Loud Presencia", value: binding(\.loudPres, key: "loudPres"), range: 0 ... 18, step: 0.5, unit: " dB")
                    paramSlider(title: "Loud High-Pass", value: binding(\.loudHP, key: "loudHP"), range: 40 ... 320, step: 5, unit: " Hz")
                }

                paramSlider(title: "Gain Mic", value: binding(\.gain, key: "gain"), range: -24 ... 36, step: 0.5, unit: " dB")

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    chipToggle(title: "Over", value: binding(\.useOverMode, key: "useOverMode"))
                    chipToggle(title: "Blazin", value: binding(\.useBlazin, key: "useBlazin"))
                    chipToggle(title: "Sweet", value: binding(\.useSweetChain, key: "useSweetChain"))
                    chipToggle(title: "Anti-Overtalk", value: binding(\.antiOvertalk, key: "antiOvertalk"))
                }
            }
        }
    }

    private var stereoTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "ENRUTAMIENTO ESTÉREO") {
                HStack(spacing: 5) {
                    ForEach(["Stereo", "Mono", "Left", "Right"], id: \.self) { route in
                        let active = state.outputRouting == route
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            state.outputRouting = route
                            sendParam("outputRouting", stringValue: route)
                        } label: {
                            Text(route)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? accentBlue : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                paramSlider(title: "Haas Delay", value: binding(\.micHaas, key: "micHaas"), range: 0 ... 35, step: 0.5, unit: " ms")
                paramSlider(title: "QuickHaas", value: binding(\.micQuickHaas, key: "micQuickHaas"), range: 0 ... 100, step: 1, unit: "%")
                paramSlider(title: "Wider", value: binding(\.micWider, key: "micWider"), range: 0 ... 100, step: 1, unit: "%")
            }

            sectionCard(title: "IN-HEAD & POSICIÓN 3D") {
                paramSlider(title: "In-Head Pan", value: binding(\.micInHeadPan, key: "micInHeadPan"), range: -1 ... 1, step: 0.05, unit: "")
                paramToggle(title: "Auto In-Head", value: binding(\.micAutoInHead, key: "micAutoInHead"))
                paramSlider(title: "Pos 3D X", value: binding(\.micPosX, key: "micPosX"), range: -10 ... 10, step: 0.5, unit: "")
                paramSlider(title: "Pos 3D Y", value: binding(\.micPosY, key: "micPosY"), range: -10 ... 10, step: 0.5, unit: "")
                paramSlider(title: "Pos 3D Z", value: binding(\.micPosZ, key: "micPosZ"), range: -10 ... 10, step: 0.5, unit: "")
                HStack(spacing: 6) {
                    chipToggle(title: "AutoPan", value: binding(\.micAutoPan, key: "micAutoPan"))
                    chipToggle(title: "AutoDodge", value: binding(\.micAutoDodge, key: "micAutoDodge"))
                }
            }
        }
    }

    private var vozTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "EQ PRO") {
                paramToggle(title: "Activar EQ Pro", value: binding(\.eqProOn, key: "eqProOn"))
                if state.eqProOn {
                    paramSlider(title: "High-Pass", value: binding(\.eqProHP, key: "eqProHP"), range: 20 ... 250, step: 5, unit: " Hz")
                    paramSlider(title: "Body", value: binding(\.eqProBody, key: "eqProBody"), range: -12 ... 12, step: 0.5, unit: " dB")
                    paramSlider(title: "Mud", value: binding(\.eqProMud, key: "eqProMud"), range: -12 ... 12, step: 0.5, unit: " dB")
                    paramSlider(title: "Presencia", value: binding(\.eqProPres, key: "eqProPres"), range: -12 ... 12, step: 0.5, unit: " dB")
                    paramSlider(title: "Air", value: binding(\.eqProAir, key: "eqProAir"), range: -12 ... 12, step: 0.5, unit: " dB")
                }
            }

            sectionCard(title: "EFECTOS DE VOZ") {
                paramSlider(title: "Pitch", value: binding(\.micPitch, key: "micPitch"), range: -12 ... 12, step: 0.5, unit: " st")
                paramSlider(title: "Autotune", value: binding(\.autotune, key: "autotune"), range: 0 ... 100, step: 1, unit: "%")
                paramToggle(title: "Reverb", value: binding(\.micReverb, key: "micReverb"))
                if state.micReverb {
                    paramSlider(title: "Reverb Vol", value: binding(\.micReverbVol, key: "micReverbVol"), range: 0 ... 1.5, step: 0.05, unit: "")
                    paramSlider(title: "Reverb Decay", value: binding(\.micReverbDecay, key: "micReverbDecay"), range: 0.1 ... 1.0, step: 0.05, unit: "")
                }
                paramToggle(title: "Krystal", value: binding(\.krystalEnabled, key: "krystalEnabled"))
                if state.krystalEnabled {
                    paramSlider(title: "Krystal Drive", value: binding(\.krystalDrive, key: "krystalDrive"), range: 0 ... 20, step: 0.5, unit: "")
                    paramSlider(title: "Krystal Mix", value: binding(\.krystalMix, key: "krystalMix"), range: 0 ... 1, step: 0.05, unit: "")
                }
                paramToggle(title: "Self-Monitor (Escucharse)", value: binding(\.selfMonitor, key: "selfMonitor"))
                if state.selfMonitor {
                    paramSlider(title: "Monitor Vol", value: binding(\.selfMonitorVol, key: "selfMonitorVol"), range: 0 ... 2.0, step: 0.05, unit: "")
                }
            }
        }
    }

    private var mp3Tab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "REPRODUCTOR MP3 / AUDIO AL MIC") {
                Text(state.mp3FileName.isEmpty ? "Ningún archivo cargado (máx. 16 MB)" : "Cargado: \(state.mp3FileName)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(state.mp3FileName.isEmpty ? .white.opacity(0.6) : accentGreen)
                    .lineLimit(2)

                if let msg = mp3StatusMessage {
                    Text(msg)
                        .font(.system(size: 10))
                        .foregroundColor(accentAmber)
                }

                HStack(spacing: 6) {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        showMp3Importer = true
                    } label: {
                        Label("Cargar", systemImage: "folder.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(accentBlue))
                    }
                    .buttonStyle(.plain)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.playMp3()") { _ in
                            self.pollMeterFromBridge()
                        }
                    } label: {
                        Label("Play", systemImage: "play.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(accentGreen))
                    }
                    .buttonStyle(.plain)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.stopMp3()") { _ in
                            self.pollMeterFromBridge()
                        }
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(accentRed.opacity(0.85)))
                    }
                    .buttonStyle(.plain)
                }

                paramSlider(title: "Volumen MP3", value: binding(\.mp3Vol, key: "mp3Vol"), range: 0 ... 10, step: 0.25, unit: "x")
                paramSlider(title: "MP3 Boost", value: binding(\.mp3DbBoost, key: "mp3DbBoost"), range: 0 ... 24, step: 1, unit: " dB")
                paramToggle(title: "Mutear Mic al sonar MP3", value: binding(\.muteMicOnMp3, key: "muteMicOnMp3"))
                paramToggle(title: "Parar MP3 al mutear", value: binding(\.autoStopMp3OnMute, key: "autoStopMp3OnMute"))
            }
        }
    }

    private var estiloTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "PRESETS RÁPIDOS") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    presetButton("Limpio", id: "clean", color: accentGreen)
                    presetButton("Broadcast", id: "broadcast", color: accentBlue)
                    presetButton("Stereo Wide", id: "stereoWide", color: accentBlue)
                    presetButton("Loud Max", id: "loudMax", color: accentRed)
                    presetButton("Krystal", id: "krystal", color: accentAmber)
                }
            }

            sectionCard(title: "PERFIL & APARIENCIA") {
                paramToggle(title: "Perfil Yeti Classic", value: binding(\.micYetiClassic, key: "micYetiClassic"))
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Opacidad del panel")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.88))
                        Spacer()
                        Text("\(Int(round(panelOpacity * 100)))%")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(accentBlue)
                    }
                    Slider(value: $panelOpacity, in: 0.65 ... 1.0, step: 0.05)
                        .tint(accentBlue)
                }
            }
        }
    }

    private var radarTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "ESTADO DE AUDIO EN VIVO") {
                infoRow("Nivel TX", value: String(format: "%.1f dB (PK %.0f%%)", state.txDb, min(100, state.txPeak * 100)), accent: state.txDb > -8 ? accentRed : accentGreen)
                infoRow("AudioContext", value: state.ctxState.uppercased(), accent: state.ctxState == "running" ? accentGreen : accentAmber)
                infoRow("SDP / Opus", value: state.netStatus.uppercased(), accent: state.netStatus == "ok" ? accentGreen : .white.opacity(0.75))
                Text(state.netDetail)
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.68))
            }

            sectionCard(title: "RUTA IOS (BLUETOOTH / MIC)") {
                infoRow("Salida iOS", value: voiceModule.activeRouteName, accent: voiceModule.isA2DPSplitActive ? accentGreen : .white)
                infoRow("Entrada iOS", value: voiceModule.activeInputRouteName, accent: accentBlue)
                infoRow("Modo BT Hi-Fi", value: voiceModule.isA2DPSplitActive ? "A2DP STEREO ACTIVO" : "Estándar", accent: voiceModule.isA2DPSplitActive ? accentGreen : .white.opacity(0.7))

                HStack(spacing: 6) {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.forceStereo()") { _ in
                            self.pollMeterFromBridge()
                        }
                    } label: {
                        Text("Forzar Stereo")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(accentBlue))
                    }
                    .buttonStyle(.plain)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.resumeAudio()") { _ in
                            self.pollMeterFromBridge()
                        }
                    } label: {
                        Text("Reanudar Audio")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8).fill(accentGreen))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var confiTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionCard(title: "MODO STREAM HARDWARE") {
                HStack(spacing: 8) {
                    Image(systemName: "eye.slash.fill")
                        .foregroundColor(accentGreen)
                    Text("Invisible en capturas, grabaciones, AirPlay y transmisiones Go Live. Solo tú puedes ver este panel.")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(accentGreen)
                }

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    preferences.audioInputRoute = .builtInMic
                    preferences.audioOutputRoute = .auto
                    voiceModule.reassertAudioRouteNow()
                } label: {
                    Label("Forzar BT Hi-Fi + Mic iPhone", systemImage: "headphones")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(accentBlue))
                }
                .buttonStyle(.plain)
            }

            sectionCard(title: "CODEC OPUS") {
                HStack(spacing: 4) {
                    ForEach([96000.0, 128000.0, 256000.0, 510000.0], id: \.self) { bps in
                        let selected = abs(state.bitrate - bps) < 5000
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            state.bitrate = bps
                            sendParam("bitrate", numberValue: bps)
                        } label: {
                            Text("\(Int(bps / 1000))k")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(selected ? accentGreen : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                paramToggle(title: "Opus DTX (Ahorro silencio)", value: binding(\.opusDTX, key: "opusDTX"))
                paramToggle(title: "Opus FEC (Corrección)", value: binding(\.opusFEC, key: "opusFEC"))

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    applyPreset("clean")
                } label: {
                    Text("Restablecer Hook (Limpio)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(accentRed.opacity(0.85)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Bottom Meter Bar

    private var bottomMeterBar: some View {
        HStack(spacing: 8) {
            Text("TX")
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .foregroundColor(.white.opacity(0.75))

            GeometryReader { barGeo in
                let normalized = max(0, min(1, (state.txDb + 60.0) / 60.0))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.10))
                    Capsule()
                        .fill(normalized > 0.86 ? accentRed : (normalized > 0.65 ? accentAmber : accentGreen))
                        .frame(width: max(2, barGeo.size.width * normalized))
                }
            }
            .frame(height: 6)

            Text(String(format: "%.0fdB", state.txDb))
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 34, alignment: .trailing)

            Text("Vol PC \(Int(round(state.discordInputVol * 100)))%")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(accentBlue)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.30))
    }

    // MARK: - Reusable UI Components

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .foregroundColor(.white.opacity(0.6))
            content()
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(cardBG)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private func paramSlider(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
                Spacer()
                Text(formatNumber(value.wrappedValue, step: step) + unit)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(accentBlue)
            }
            Slider(value: value, in: range, step: step)
                .tint(accentBlue)
        }
    }

    private func paramToggle(title: String, value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
        }
        .tint(accentBlue)
    }

    private func chipToggle(title: String, value: Binding<Bool>) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            value.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(value.wrappedValue ? accentBlue : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
    }

    private func presetButton(_ title: String, id: String, color: Color) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            applyPreset(id)
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.85)))
        }
        .buttonStyle(.plain)
    }

    private func infoRow(_ label: String, value: String, accent: Color) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))
            Spacer()
            Text(value)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(accent)
                .lineLimit(1)
        }
    }

    // MARK: - Bindings & JS Bridge Helpers

    private func binding(_ keyPath: WritableKeyPath<HookBridgeState, Double>, key: String) -> Binding<Double> {
        Binding(
            get: { state[keyPath: keyPath] },
            set: { newVal in
                state[keyPath: keyPath] = newVal
                sendParam(key, numberValue: newVal)
            }
        )
    }

    private func binding(_ keyPath: WritableKeyPath<HookBridgeState, Bool>, key: String) -> Binding<Bool> {
        Binding(
            get: { state[keyPath: keyPath] },
            set: { newVal in
                state[keyPath: keyPath] = newVal
                sendParam(key, boolValue: newVal)
            }
        )
    }

    private func sendParam(_ key: String, numberValue: Double) {
        let safeKey = jsonString(key)
        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.setParam(\(safeKey), \(numberValue))")
    }

    private func sendParam(_ key: String, boolValue: Bool) {
        let safeKey = jsonString(key)
        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.setParam(\(safeKey), \(boolValue ? "true" : "false"))")
    }

    private func sendParam(_ key: String, stringValue: String) {
        let safeKey = jsonString(key)
        let safeVal = jsonString(stringValue)
        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.setParam(\(safeKey), \(safeVal))")
    }

    private func sendPowerModule(_ mod: String) {
        let safeMod = jsonString(mod)
        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.setPowerModule(\(safeMod))")
    }

    private func applyPreset(_ id: String) {
        let safeID = jsonString(id)
        controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.applyPreset(\(safeID))") { _ in
            self.syncFullStateFromBridge()
        }
    }

    private func syncFullStateFromBridge() {
        controller.evaluateHookJS("window.__landerHookBridge ? window.__landerHookBridge.getState() : null") { raw in
            guard let jsonStr = raw as? String,
                  let data = jsonStr.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode(HookBridgeState.self, from: data) else {
                return
            }
            self.state = decoded
        }
    }

    private func pollMeterFromBridge() {
        controller.evaluateHookJS("window.__landerHookBridge ? window.__landerHookBridge.getMeter() : null") { raw in
            guard let jsonStr = raw as? String,
                  let data = jsonStr.data(using: .utf8),
                  let snap = try? JSONDecoder().decode(HookMeterSnapshot.self, from: data) else {
                return
            }
            self.state.txDb = snap.txDb
            self.state.txPeak = snap.txPeak
            self.state.ctxState = snap.ctxState
            self.state.netStatus = snap.netStatus
            self.state.netDetail = snap.netDetail
            self.state.isMp3Playing = snap.isMp3Playing
            if !snap.mp3FileName.isEmpty {
                self.state.mp3FileName = snap.mp3FileName
            }
        }
    }

    private func handleMp3Import(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            mp3StatusMessage = "Error al abrir audio: \(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
                let fileSize = (attrs[.size] as? NSNumber)?.intValue ?? 0
                if fileSize > 16 * 1024 * 1024 {
                    mp3StatusMessage = "Archivo muy grande (>16 MB). Usa un audio más corto para cuidar RAM."
                    return
                }
                let data = try Data(contentsOf: url)
                let b64 = data.base64EncodedString()
                let fileName = url.lastPathComponent
                let ext = url.pathExtension.lowercased()
                let mime: String = {
                    switch ext {
                    case "wav": return "audio/wav"
                    case "m4a": return "audio/mp4"
                    case "ogg": return "audio/ogg"
                    default: return "audio/mpeg"
                    }
                }()
                let js = "window.__landerHookBridge && window.__landerHookBridge.loadMp3Base64(\(jsonString(b64)), \(jsonString(mime)), \(jsonString(fileName)))"
                controller.evaluateHookJS(js) { _ in
                    self.state.mp3FileName = fileName
                    self.mp3StatusMessage = "Audio listo para reproducir."
                }
            } catch {
                mp3StatusMessage = "No se pudo leer el archivo."
            }
        }
    }

    private func dragGesture(geo: GeometryProxy, width: CGFloat, height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($dragDelta) { value, dragState, _ in
                dragState = value.translation
            }
            .onEnded { value in
                let nextX = clamp(
                    panelOffset.width + value.translation.width,
                    min: 8,
                    max: max(8, geo.size.width - width - 8)
                )
                let nextY = clamp(
                    panelOffset.height + value.translation.height,
                    min: max(geo.safeAreaInsets.top + 4, 28),
                    max: max(28, geo.size.height - height - max(geo.safeAreaInsets.bottom, 12))
                )
                panelOffset = CGSize(width: nextX, height: nextY)
            }
    }

    private func clamp(_ value: CGFloat, min minVal: CGFloat, max maxVal: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, minVal), maxVal)
    }

    private func formatNumber(_ value: Double, step: Double) -> String {
        step >= 1.0 ? String(format: "%.0f", value) : String(format: "%.1f", value)
    }

    private func jsonString(_ value: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [value]),
           let arr = String(data: data, encoding: .utf8),
           arr.count >= 2 {
            return String(arr.dropFirst().dropLast())
        }
        return "\"\""
    }
}
