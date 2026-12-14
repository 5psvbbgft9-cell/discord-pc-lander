import SwiftUI

struct ContentView: View {
    @ObservedObject private var store: DiscordClientStore
    @ObservedObject private var preferences: DiscordPreferences
    @ObservedObject private var clipsModule: DiscordClipsModule
    @ObservedObject private var voiceModule: DiscordVoiceModule

    @State private var showControls: Bool = false
    @State private var showQuickZoomHUD: Bool = false
    @State private var showQuickSwitcher: Bool = false
    @State private var pinchStartZoomPercent: Double? = nil

    // Draggable Floating Zoom Pill position state
    @State private var pillOffset: CGSize? = nil
    @State private var pillDragDelta: CGSize = .zero

    private let quickZoomPresets: [Double] = [25, 50, 75, 100, 200, 500]

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordYellow = Color(red: 240 / 255, green: 178 / 255, blue: 50 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)
    private let discordMuted = Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255)

    @MainActor
    init() {
        self._store = ObservedObject(wrappedValue: DiscordClientStore.shared)
        self._preferences = ObservedObject(wrappedValue: DiscordPreferences.shared)
        self._clipsModule = ObservedObject(wrappedValue: DiscordClipsModule.shared)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
    }

    private var formattedClipSeconds: String {
        let mins = clipsModule.recordingSeconds / 60
        let secs = clipsModule.recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private var connectionStatusColor: Color {
        switch store.connectionState {
        case .connected:
            return discordGreen
        case .connecting, .reconnecting:
            return discordYellow
        case .error:
            return discordRed
        case .disconnected:
            return discordMuted
        }
    }

    var body: some View {
        ZStack {
            discordDarkBG.ignoresSafeArea()

            // Main Vertical Layout: Titlebar strictly ABOVE and OUTSIDE the zoomed canvas
            VStack(spacing: 0) {
                if preferences.showDesktopTitlebar {
                    windowsDesktopTitlebar
                        .zIndex(100)
                }

                zoomableWorkspaceCanvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .zIndex(1)
            }

            // 120Hz ProMotion Overlay HUD (strictly outside zoomed canvas)
            if preferences.showOverlayHUD {
                DiscordOverlayHUDView(
                    store: store,
                    onOpenQuickSwitcher: {
                        showQuickSwitcher = true
                    },
                    onOpenControls: {
                        openControlsSheet()
                    }
                )
                .zIndex(150)
                .transition(.opacity)
            }

            // Always-On-Top Draggable Floating Zoom & Controls Pill (strictly outside zoomed canvas)
            if preferences.showFloatingControlPill {
                floatingZoomPillLayer
                    .zIndex(200)
                    .allowsHitTesting(true)
            }

            // Expandable Inline Quick Zoom HUD Bar (1%–500% live slider + presets)
            if showQuickZoomHUD {
                quickZoomHUDOverlay
                    .zIndex(210)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Error Toast Banner
            if let errorMessage = store.lastErrorBanner, !errorMessage.isEmpty {
                errorToastBanner(message: errorMessage)
                    .zIndex(220)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // Quick Switcher Modal (Ctrl+K)
            if showQuickSwitcher {
                DesktopQuickSwitcherModal(
                    store: store,
                    onDismiss: {
                        showQuickSwitcher = false
                    }
                )
                .zIndex(250)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: preferences.showOverlayHUD)
        .animation(.easeInOut(duration: 0.18), value: showQuickZoomHUD)
        .animation(.easeInOut(duration: 0.16), value: showQuickSwitcher)
        .animation(.easeInOut(duration: 0.18), value: store.lastErrorBanner != nil)
        .preferredColorScheme(.dark)
        .statusBarHidden(false)
        .onReceive(NotificationCenter.default.publisher(for: .discordRPCDidChange)) { _ in
            store.pushPresenceUpdate()
        }
        .sheet(isPresented: $showControls) {
            ControlCenterSheet(
                preferences: preferences,
                store: store
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Top Layer: Windows Discord PC Titlebar (zIndex 100, NEVER inside zoom)

    private var windowsDesktopTitlebar: some View {
        HStack(spacing: 6) {
            // Left identity & Gateway live ping
            HStack(spacing: 5) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(discordBlurple)

                Text("DISCORD PC · RUST v8")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(0.4)
                    .foregroundColor(.white.opacity(0.94))
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Circle()
                        .fill(connectionStatusColor)
                        .frame(width: 6, height: 6)

                    if store.gatewayPingMs > 0 {
                        Text("\(store.gatewayPingMs)ms")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                    } else {
                        Text(store.connectionState.isConnected ? "OK" : preferences.releaseChannel.rawValue.uppercased())
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.75))
                    }
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    Capsule(style: .continuous)
                        .fill(discordSurface)
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                )

                if voiceModule.isCallActive || store.activeVoiceChannelID != nil {
                    Image(systemName: "waveform")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(discordGreen)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 4)

            // Right Controls (scrollable on compact portrait screens so nothing clips)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    // Instant - / % / + Zoom Quick Pill right in Titlebar
                    HStack(spacing: 0) {
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.stepZoom(by: -10)
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(.white.opacity(0.9))
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Reducir zoom 10%")

                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            showQuickZoomHUD.toggle()
                        } label: {
                            Text("\(Int(round(preferences.zoomPercent)))%")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(showQuickZoomHUD ? .white : discordBlurple)
                                .padding(.horizontal, 5)
                                .frame(height: 22)
                                .background(showQuickZoomHUD ? discordBlurple : Color.clear)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Abrir barra rápida de zoom 1% a 500%")

                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.stepZoom(by: 10)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(.white.opacity(0.9))
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Aumentar zoom 10%")
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(discordSurface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    // Quick Switcher (Ctrl+K)
                    if store.isAuthenticated {
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            showQuickSwitcher = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Ctrl+K")
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            }
                            .foregroundColor(.white.opacity(0.88))
                            .padding(.horizontal, 6)
                            .frame(height: 22)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(discordSurface))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Buscador rápido Ctrl+K")
                    }

                    // Clip Record / Stop button
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        clipsModule.toggleRecording()
                    } label: {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(clipsModule.isRecording ? discordRed : Color.white.opacity(0.6))
                                .frame(width: 7, height: 7)

                            if clipsModule.isRecording {
                                Text(formattedClipSeconds)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(discordRed)
                            }
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(clipsModule.isRecording ? discordRed.opacity(0.22) : discordSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(clipsModule.isRecording ? discordRed.opacity(0.5) : Color.clear, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(clipsModule.isRecording ? "Detener clip" : "Grabar clip")

                    // 120Hz Overlay HUD toggle
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        preferences.showOverlayHUD.toggle()
                    } label: {
                        Image(systemName: "gauge.with.dots.needle.67percent")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(preferences.showOverlayHUD ? .white : .white.opacity(0.78))
                            .frame(width: 24, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(preferences.showOverlayHUD ? discordBlurple : discordSurface)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Overlay HUD 120Hz")

                    // Member List toggle
                    if store.isAuthenticated {
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.showMemberList.toggle()
                        } label: {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(preferences.showMemberList ? .white : .white.opacity(0.72))
                                .frame(width: 24, height: 22)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(preferences.showMemberList ? discordBlurple.opacity(0.85) : discordSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Mostrar u ocultar lista de miembros")
                    }

                    // Controls Gear button
                    Button {
                        openControlsSheet()
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.95))
                            .frame(width: 26, height: 22)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(discordBlurple))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Abrir Controles de Discord PC")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(discordDarkBG)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }

    // MARK: - Main Workspace Canvas: True 1%–500% Zoom Engine

    private var zoomableWorkspaceCanvas: some View {
        GeometryReader { geo in
            let containerW = max(geo.size.width, 1)
            let containerH = max(geo.size.height, 1)
            let s = preferences.zoomScale // 0.01 ... 5.00 (1% ... 500%)

            Group {
                if s <= 1.0 {
                    // Safe virtual layout cap at 4800x3200 for ultra-tiny 1%-8% while preserving true visual .scaleEffect down to 1%
                    let safeDivisor = max(s, 0.08)
                    let virtualW = min(max(containerW / safeDivisor, 960), 4800)
                    let virtualH = min(max(containerH / safeDivisor, 540), 3200)
                    let scaledW = virtualW * s
                    let scaledH = virtualH * s

                    if scaledW > containerW + 1.0 || scaledH > containerH + 1.0 {
                        // When a 960px+ desktop scaled to e.g. 75%-100% is wider than a portrait phone, allow smooth 2D panning
                        ScrollView([.horizontal, .vertical], showsIndicators: true) {
                            workspaceContent
                                .frame(width: virtualW, height: virtualH)
                                .scaleEffect(s, anchor: .topLeading)
                                .frame(
                                    width: max(containerW, scaledW),
                                    height: max(containerH, scaledH),
                                    alignment: .topLeading
                                )
                        }
                        .frame(width: containerW, height: containerH)
                    } else {
                        // Fits cleanly inside viewport (including true miniature zoom all the way down to 1%!)
                        workspaceContent
                            .frame(width: virtualW, height: virtualH)
                            .scaleEffect(s, anchor: .center)
                            .frame(width: containerW, height: containerH, alignment: .center)
                    }
                } else {
                    // >100% up to 500%: full 2D scrollable zoomed canvas
                    let baseW = max(containerW, 1180)
                    let baseH = max(containerH, 680)
                    let scaledW = baseW * s
                    let scaledH = baseH * s

                    ScrollView([.horizontal, .vertical], showsIndicators: true) {
                        workspaceContent
                            .frame(width: baseW, height: baseH)
                            .scaleEffect(s, anchor: .topLeading)
                            .frame(width: scaledW, height: scaledH, alignment: .topLeading)
                    }
                    .frame(width: containerW, height: containerH)
                }
            }
            .background(discordDarkBG)
            .contentShape(Rectangle())
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { value in
                        let base = pinchStartZoomPercent ?? preferences.zoomPercent
                        if pinchStartZoomPercent == nil {
                            pinchStartZoomPercent = base
                        }
                        let nextPercent = (base * Double(value.magnification)).rounded()
                        preferences.setZoomPercent(nextPercent)
                    }
                    .onEnded { _ in
                        pinchStartZoomPercent = nil
                    }
            )
        }
    }

    @ViewBuilder
    private var workspaceContent: some View {
        if store.isAuthenticated {
            DesktopWorkspaceView(
                store: store,
                preferences: preferences,
                onOpenQuickSwitcher: {
                    showQuickSwitcher = true
                },
                onOpenControls: {
                    openControlsSheet()
                }
            )
        } else {
            DesktopLoginView(store: store)
        }
    }

    // MARK: - Always-On-Top Draggable Floating Zoom & Controls Pill (zIndex 200)

    private var floatingZoomPillLayer: some View {
        GeometryReader { geo in
            let pillWidth: CGFloat = 170
            let pillHeight: CGFloat = 38
            let defaultPos = CGSize(
                width: max(10, geo.size.width - pillWidth - 12),
                height: max(54, geo.size.height - pillHeight - 24)
            )
            let basePos = pillOffset ?? defaultPos
            let clampedX = min(max(basePos.width + pillDragDelta.width, 8), max(8, geo.size.width - pillWidth - 8))
            let clampedY = min(max(basePos.height + pillDragDelta.height, 44), max(44, geo.size.height - pillHeight - 10))

            HStack(spacing: 4) {
                // Drag grip
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(discordMuted)
                    .padding(.leading, 6)
                    .padding(.trailing, 2)

                // Zoom Out (-)
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    preferences.stepZoom(by: -10)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(discordDarkBG))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reducir zoom")

                // Live % (tap opens inline 1%–500% Quick Zoom HUD Bar)
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    showQuickZoomHUD.toggle()
                } label: {
                    Text("\(Int(round(preferences.zoomPercent)))%")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .frame(minWidth: 44, minHeight: 28)
                        .padding(.horizontal, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(showQuickZoomHUD ? discordBlurple : discordBlurple.opacity(0.28))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abrir slider de zoom 1% a 500%")

                // Zoom In (+)
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    preferences.stepZoom(by: 10)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(discordDarkBG))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aumentar zoom")

                // Gear -> Control Center Sheet
                Button {
                    openControlsSheet()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(discordBlurple))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abrir centro de control")
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(discordSurface.opacity(0.96))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.white.opacity(0.16), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.48), radius: 12, x: 0, y: 5)
            .offset(x: clampedX, y: clampedY)
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        pillDragDelta = value.translation
                    }
                    .onEnded { value in
                        let finalX = min(max(basePos.width + value.translation.width, 8), max(8, geo.size.width - pillWidth - 8))
                        let finalY = min(max(basePos.height + value.translation.height, 44), max(44, geo.size.height - pillHeight - 10))
                        pillOffset = CGSize(width: finalX, height: finalY)
                        pillDragDelta = .zero
                    }
            )
        }
    }

    // MARK: - Inline Quick Zoom HUD Bar (1% — Slider 1...500 — 500% + Presets)

    private var quickZoomHUDOverlay: some View {
        VStack {
            Spacer()

            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(discordBlurple)

                    Text("Zoom Libre")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)

                    Text("\(Int(round(preferences.zoomPercent)))%")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundColor(discordBlurple)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(discordBlurple.opacity(0.18)))

                    Spacer()

                    Button("Reset 75%") {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        preferences.setZoomPercent(75)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(discordDarkBG))
                    .buttonStyle(.plain)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        showQuickZoomHUD = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(discordMuted)
                    }
                    .buttonStyle(.plain)
                }

                // Live 1% ... 500% Slider
                HStack(spacing: 10) {
                    Text("1%")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(discordMuted)

                    Slider(value: $preferences.zoomPercent, in: 1...500, step: 1)
                        .tint(discordBlurple)

                    Text("500%")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(discordMuted)
                }

                // Preset Chips: 25%, 50%, 75%, 100%, 200%, 500%
                HStack(spacing: 6) {
                    ForEach(quickZoomPresets, id: \.self) { preset in
                        let isActive = Int(round(preferences.zoomPercent)) == Int(preset)
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.setZoomPercent(preset)
                        } label: {
                            Text("\(Int(preset))%")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(isActive ? .white : .white.opacity(0.82))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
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
            .padding(14)
            .frame(maxWidth: 460)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(discordSurface.opacity(0.97))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 8)
            .padding(.horizontal, 14)
            .padding(.bottom, 74)
        }
    }

    // MARK: - Error Toast Banner

    private func errorToastBanner(message: String) -> some View {
        VStack {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(discordRed)

                Text(message)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(2)

                Spacer(minLength: 4)

                Button {
                    store.lastErrorBanner = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: 480)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(red: 42 / 255, green: 26 / 255, blue: 28 / 255).opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(discordRed.opacity(0.55), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.45), radius: 12, x: 0, y: 4)
            .padding(.horizontal, 16)
            .padding(.top, preferences.showDesktopTitlebar ? 46 : 12)

            Spacer()
        }
    }

    // MARK: - Helpers

    private func openControlsSheet() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        showQuickZoomHUD = false
        showControls = true
    }
}

// MARK: - Desktop Quick Switcher Modal (Ctrl+K)

private struct QuickSwitcherResult: Identifiable {
    enum Target {
        case dm(DPCDMChannel)
        case guild(DPCGuild)
        case channel(guild: DPCGuild, channel: DPCChannel)
    }

    let id: String
    let title: String
    let subtitle: String
    let iconName: String
    let isVoice: Bool
    let target: Target
}

private struct DesktopQuickSwitcherModal: View {
    @ObservedObject var store: DiscordClientStore
    let onDismiss: () -> Void

    @State private var query: String = ""

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordMuted = Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255)

    @MainActor
    init(store: DiscordClientStore, onDismiss: @escaping () -> Void) {
        self._store = ObservedObject(wrappedValue: store)
        self.onDismiss = onDismiss
    }

    private var results: [QuickSwitcherResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var items: [QuickSwitcherResult] = []

        for dm in store.dmChannels {
            let matches = trimmed.isEmpty
                || dm.displayName.lowercased().contains(trimmed)
                || dm.recipientUsername.lowercased().contains(trimmed)
            if matches {
                items.append(
                    QuickSwitcherResult(
                        id: "dm_\(dm.id)",
                        title: dm.displayName,
                        subtitle: "Mensaje directo",
                        iconName: "at",
                        isVoice: false,
                        target: .dm(dm)
                    )
                )
            }
        }

        for guild in store.guilds {
            if trimmed.isEmpty || guild.name.lowercased().contains(trimmed) {
                items.append(
                    QuickSwitcherResult(
                        id: "guild_\(guild.id)",
                        title: guild.name,
                        subtitle: "Servidor",
                        iconName: "server.rack",
                        isVoice: false,
                        target: .guild(guild)
                    )
                )
            }

            for channel in guild.channels where !channel.isCategory {
                let matches = trimmed.isEmpty
                    || channel.name.lowercased().contains(trimmed)
                    || guild.name.lowercased().contains(trimmed)
                if matches {
                    items.append(
                        QuickSwitcherResult(
                            id: "ch_\(guild.id)_\(channel.id)",
                            title: channel.name,
                            subtitle: guild.name,
                            iconName: channel.isVoice ? "speaker.wave.2.fill" : "number",
                            isVoice: channel.isVoice,
                            target: .channel(guild: guild, channel: channel)
                        )
                    )
                }
            }
        }

        return Array(items.prefix(40))
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.68)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }

            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(discordBlurple)

                    TextField("¿Adónde te gustaría ir? (Servidores, canales, DMs...)", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)

                    Button {
                        onDismiss()
                    } label: {
                        Text("ESC")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(discordMuted)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 5).fill(discordDarkBG))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(discordDarkBG)
                )

                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if results.isEmpty {
                            Text("No se encontraron servidores, canales ni mensajes directos.")
                                .font(.system(size: 13))
                                .foregroundColor(discordMuted)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 24)
                        } else {
                            ForEach(results) { item in
                                Button {
                                    activate(item)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.iconName)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(item.isVoice ? discordGreen : discordMuted)
                                            .frame(width: 22)

                                        Text(item.title)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)

                                        Spacer(minLength: 6)

                                        Text(item.subtitle)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(discordMuted)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.white.opacity(0.04))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(maxHeight: 280)
            }
            .padding(16)
            .frame(maxWidth: 520)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(discordSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.6), radius: 24, x: 0, y: 12)
            .padding(.horizontal, 20)
        }
    }

    private func activate(_ item: QuickSwitcherResult) {
        DiscordUtilsModule.shared.triggerLightHaptic()
        switch item.target {
        case .dm(let dm):
            store.selectHomeDMs()
            store.selectChannel(dm.id)
        case .guild(let guild):
            store.selectGuild(guild.id)
        case .channel(let guild, let channel):
            store.selectGuild(guild.id)
            if channel.isVoice {
                store.joinVoiceChannel(channel)
            } else {
                store.selectChannel(channel.id)
            }
        }
        onDismiss()
    }
}
