import SwiftUI
import WebKit

struct ContentView: View {
    @StateObject private var controller = DesktopWebController()
    @ObservedObject private var preferences: DiscordPreferences
    @ObservedObject private var clipsModule: DiscordClipsModule
    @ObservedObject private var voiceModule: DiscordVoiceModule

    @State private var webViewRevision: Int = 0
    @State private var showControls: Bool = false
    @State private var showQuickZoomBar: Bool = false
    @State private var pillOffset: CGSize = .zero
    @GestureState private var pillDragDelta: CGSize = .zero

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)
    private let quickZoomPresets: [Int] = [25, 35, 45, 60, 75, 100, 150, 250, 500]
    private let monitorPresets: [(label: String, width: Double)] = [
        ("HD", 1280),
        ("1080p", 1920),
        ("2K", 2560),
        ("4K", 3400)
    ]

    @MainActor
    init() {
        self._preferences = ObservedObject(wrappedValue: DiscordPreferences.shared)
        self._clipsModule = ObservedObject(wrappedValue: DiscordClipsModule.shared)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
    }

    private var webViewIdentity: String {
        "\(preferences.equicordEnabled)-\(preferences.hookEnabled)-\(preferences.fullDesktopNativeShim)-\(preferences.releaseChannel.rawValue)-\(webViewRevision)"
    }

    private var popupSheetPresented: Binding<Bool> {
        Binding(
            get: { controller.popupWebView != nil },
            set: { isPresented in
                if !isPresented {
                    controller.dismissPopup()
                }
            }
        )
    }

    private var formattedClipSeconds: String {
        let mins = clipsModule.recordingSeconds / 60
        let secs = clipsModule.recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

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

    var body: some View {
        ZStack {
            discordDarkBG.ignoresSafeArea()

            VStack(spacing: 0) {
                if preferences.showDesktopTitlebar {
                    windowsDesktopTitlebar
                }

                DesktopWebView(
                    controller: controller,
                    scaleMode: preferences.scaleMode,
                    customZoom: preferences.customZoom,
                    releaseChannel: preferences.releaseChannel,
                    equicordEnabled: preferences.equicordEnabled,
                    hookEnabled: preferences.hookEnabled,
                    fullDesktopNativeShim: preferences.fullDesktopNativeShim,
                    onOpenControls: {
                        openControlsSheet()
                    },
                    onToggleZoomPill: {
                        toggleFloatingZoomPill()
                    }
                )
                .id(webViewIdentity)
                .ignoresSafeArea(.container, edges: [.bottom, .horizontal])
                .ignoresSafeArea(.keyboard, edges: .all)
            }
            .ignoresSafeArea(.keyboard, edges: .all)

            if controller.isLoading && controller.loadError == nil {
                DesktopLaunchSplash(
                    releaseChannel: preferences.releaseChannel,
                    equicordEnabled: preferences.equicordEnabled,
                    fullDesktopNativeShim: preferences.fullDesktopNativeShim,
                    discordDarkBG: discordDarkBG,
                    discordBlurple: discordBlurple
                )
                .transition(.opacity)
                .zIndex(20)
            }

            if let errorMessage = controller.loadError {
                errorOverlay(message: errorMessage)
                    .transition(.opacity)
                    .zIndex(30)
            }

            if preferences.showOverlayHUD && !controller.isLoading && controller.loadError == nil {
                DiscordOverlayHUDView(
                    controller: controller,
                    onOpenControls: {
                        openControlsSheet()
                    }
                )
                .transition(.opacity)
                .zIndex(40)
            }

            if preferences.showFloatingControlPill {
                floatingControlPillOverlay
                    .zIndex(9999)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .all)
        .animation(.easeOut(duration: 0.15), value: controller.isLoading)
        .animation(.easeInOut(duration: 0.2), value: controller.loadError != nil)
        .animation(.easeInOut(duration: 0.18), value: preferences.showOverlayHUD)
        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: showQuickZoomBar)
        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: preferences.showFloatingControlPill)
        .preferredColorScheme(.dark)
        .statusBarHidden(false)
        .onReceive(NotificationCenter.default.publisher(for: .discordDeepLinkReceived)) { notification in
            let url = (notification.object as? URL) ?? (notification.userInfo?["url"] as? URL)
            if let url {
                controller.openDeepLink(url)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordRPCDidChange)) { _ in
            controller.pushRPCUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordVoiceX10DidChange)) { _ in
            controller.pushVoiceX10Update()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordHookVisibilityDidChange)) { _ in
            controller.pushHookVisibilityUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordStreamModeDidChange)) { _ in
            controller.pushHookStreamModeUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordDeviceDidShake)) { _ in
            openControlsSheet()
        }
        .sheet(isPresented: $showControls) {
            ControlCenterSheet(
                preferences: preferences,
                controller: controller,
                onRequireWebViewReload: {
                    webViewRevision += 1
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: popupSheetPresented) {
            if let popup = controller.popupWebView {
                NavigationStack {
                    PopupWebViewSheet(webView: popup)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle(popup.url?.host ?? "Discord PC")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackground(discordDarkBG, for: .navigationBar)
                        .toolbarBackground(.visible, for: .navigationBar)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button {
                                    popup.reload()
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                }
                            }
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Cerrar") {
                                    controller.dismissPopup()
                                }
                                .fontWeight(.semibold)
                            }
                        }
                }
                .preferredColorScheme(.dark)
                .tint(discordBlurple)
            }
        }
    }

    // MARK: - Windows Discord PC Titlebar (Authentic — □ × Caption Controls)

    private var windowsDesktopTitlebar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                Text("Discord")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255))

                if voiceModule.isCallActive {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(discordGreen)
                            .frame(width: 6, height: 6)
                        Text("Yeti X")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(discordGreen)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(discordGreen.opacity(0.14)))
                }

                if controller.isStreamStealthActive {
                    HStack(spacing: 3) {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 8, weight: .bold))
                        Text("STREAM")
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                    }
                    .foregroundColor(discordBlurple)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(discordBlurple.opacity(0.16)))
                }
            }

            Spacer(minLength: 4)

            // Compact quick utility triggers (Zoom, Hook visibility, Control Center)
            HStack(spacing: 4) {
                Button {
                    toggleFloatingZoomPill()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "display")
                            .font(.system(size: 9, weight: .semibold))
                        Text("\(activeZoomPercent)%")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(preferences.showFloatingControlPill ? .white : Color(red: 181 / 255, green: 186 / 255, blue: 193 / 255))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(preferences.showFloatingControlPill ? discordBlurple.opacity(0.75) : Color.white.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mostrar u ocultar barra de zoom y resolución")

                if preferences.hookEnabled {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        preferences.hookVisible.toggle()
                    } label: {
                        Image(systemName: preferences.hookVisible ? "waveform" : "waveform.slash")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(preferences.hookVisible ? discordGreen : Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255))
                            .frame(width: 24, height: 20)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Mostrar u ocultar panel del Audio Hook")
                }

                Button {
                    openControlsSheet()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Color(red: 181 / 255, green: 186 / 255, blue: 193 / 255))
                        .frame(width: 24, height: 20)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.white.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abrir centro de control de Discord PC")
            }

            // Authentic Windows PC Caption Buttons (—  □  ×)
            HStack(spacing: 0) {
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                } label: {
                    Rectangle()
                        .fill(Color(red: 181 / 255, green: 186 / 255, blue: 193 / 255))
                        .frame(width: 10, height: 1.2)
                        .frame(width: 30, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Minimizar ventana PC")

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                } label: {
                    Rectangle()
                        .stroke(Color(red: 181 / 255, green: 186 / 255, blue: 193 / 255), lineWidth: 1.1)
                        .frame(width: 9, height: 9)
                        .frame(width: 30, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Maximizar ventana PC")

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                } label: {
                    ZStack {
                        Rectangle()
                            .fill(Color(red: 181 / 255, green: 186 / 255, blue: 193 / 255))
                            .frame(width: 11, height: 1.2)
                            .rotationEffect(.degrees(45))
                        Rectangle()
                            .fill(Color(red: 181 / 255, green: 186 / 255, blue: 193 / 255))
                            .frame(width: 11, height: 1.2)
                            .rotationEffect(.degrees(-45))
                    }
                    .frame(width: 30, height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar ventana PC")
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 2)
        .frame(height: 28)
        .background(discordDarkBG)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: 0.75)
        }
    }

    // MARK: - Overlays

    private func errorOverlay(message: String) -> some View {
        ZStack {
            discordDarkBG.opacity(0.92).ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundColor(discordBlurple)

                Text("Sin conexión con Discord PC")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)

                Text(message)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .lineLimit(4)

                HStack(spacing: 12) {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.reload()
                    } label: {
                        Label("Reintentar", systemImage: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(discordBlurple)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Button {
                        openControlsSheet()
                    } label: {
                        Label("Controles", systemImage: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.white.opacity(0.1))
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(.top, 4)
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(discordSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.5), radius: 24, x: 0, y: 12)
            .padding(.horizontal, 24)
        }
    }

    private var activeZoomPercent: Int {
        let z = preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom
        return Int(round(min(max(z, 0.01), 5.00) * 100.0))
    }

    private func stepZoom(by delta: Double) {
        DiscordUtilsModule.shared.triggerLightHaptic()
        let current = preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom
        let next = min(max(current + delta, 0.01), 5.00)
        preferences.scaleMode = .custom
        preferences.customZoom = next
        controller.applyZoom()
    }

    private var floatingControlPillOverlay: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack {
                Spacer()
                StreamProofWrapper(isProtected: preferences.streamProofMode) {
                    floatingPillBody
                }
                .fixedSize()
                .offset(
                    x: pillOffset.width + pillDragDelta.width,
                    y: pillOffset.height + pillDragDelta.height
                )
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .updating($pillDragDelta) { value, state, _ in
                            state = value.translation
                        }
                        .onEnded { value in
                            pillOffset.width += value.translation.width
                            pillOffset.height += value.translation.height
                        }
                )
            }

            if showQuickZoomBar {
                StreamProofWrapper(isProtected: preferences.streamProofMode) {
                    quickZoomCardBody
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 340)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            Spacer()
        }
        .padding(.top, preferences.showDesktopTitlebar ? 34 : 8)
        .padding(.trailing, 10)
        .padding(.leading, 10)
    }

    private var floatingPillBody: some View {
        HStack(spacing: 4) {
            Button {
                stepZoom(by: -0.05)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Más resolución (reducir escala 5%)")

            Button {
                DiscordUtilsModule.shared.triggerLightHaptic()
                showQuickZoomBar.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "display")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(showQuickZoomBar ? discordGreen : discordBlurple)

                    Text("\(activeZoomPercent)%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Abrir barra rápida de resolución y zoom 1% a 500%")

            Button {
                stepZoom(by: 0.05)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Acercar zoom 5%")

            Button {
                openControlsSheet()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 26, height: 24)
                    .background(Capsule(style: .continuous).fill(discordBlurple))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Abrir centro de control completo")

            Button {
                toggleFloatingZoomPill()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(width: 22, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ocultar barra de zoom")
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(discordSurface.opacity(0.95))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(discordBlurple.opacity(0.55), lineWidth: 1.2)
                )
        )
        .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 4)
    }

    private var quickZoomCardBody: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Monitor Virtual PC")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(controller.effectiveDesktopWidth)×\(controller.effectiveDesktopHeight) · \(activeZoomPercent)%")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(discordGreen)
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    preferences.scaleMode = .auto
                    controller.applyZoom()
                } label: {
                    Text("Auto")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(discordBlurple.opacity(0.85)))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                ForEach(monitorPresets, id: \.label) { preset in
                    let isNear = abs(controller.effectiveDesktopWidth - Int(preset.width)) < 90
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        controller.setTargetVirtualResolution(widthPixels: preset.width)
                    } label: {
                        VStack(spacing: 1) {
                            Text(preset.label)
                                .font(.system(size: 10, weight: .heavy))
                            Text("\(Int(preset.width))px")
                                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                                .opacity(0.8)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isNear ? discordBlurple : discordDarkBG)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Text("+Res")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(discordGreen)
                Slider(value: liveZoomBinding, in: 0.01...5.00, step: 0.01)
                    .tint(discordBlurple)
                Text("+Zoom")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.75))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(quickZoomPresets, id: \.self) { pct in
                        let selected = preferences.scaleMode == .custom && activeZoomPercent == pct
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.scaleMode = .custom
                            preferences.customZoom = Double(pct) / 100.0
                            controller.applyZoom()
                        } label: {
                            Text("\(pct)%")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(selected ? .white : .white.opacity(0.8))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(selected ? discordBlurple : discordDarkBG)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(discordSurface.opacity(0.97))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(discordBlurple.opacity(0.45), lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.55), radius: 14, x: 0, y: 6)
    }

    // MARK: - Helpers

    private func openControlsSheet() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        showQuickZoomBar = false
        showControls = true
    }

    private func toggleFloatingZoomPill() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        if preferences.showFloatingControlPill {
            showQuickZoomBar = false
            preferences.showFloatingControlPill = false
        } else {
            pillOffset = .zero
            preferences.showFloatingControlPill = true
        }
    }
}

// MARK: - DesktopLaunchSplash

private struct DesktopLaunchSplash: View {
    let releaseChannel: DiscordReleaseChannel
    let equicordEnabled: Bool
    let fullDesktopNativeShim: Bool
    let discordDarkBG: Color
    let discordBlurple: Color

    @State private var isPulsing: Bool = false

    private var subtitleText: String {
        let base = fullDesktopNativeShim
            ? "Equibop iOS v9.5 · Voice x10b + Yeti X + Modo Stream"
            : "Discord PC v9.5 · Modo Compatibilidad"
        return equicordEnabled ? "\(base) · Equicord" : base
    }

    var body: some View {
        ZStack {
            discordDarkBG.ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(discordBlurple)
                        .frame(width: 64, height: 64)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(0.16), lineWidth: 1)
                        )
                        .shadow(color: discordBlurple.opacity(0.35), radius: 18, x: 0, y: 6)

                    Image(systemName: "desktopcomputer")
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundColor(.white)
                }
                .scaleEffect(isPulsing ? 1.03 : 0.98)

                VStack(spacing: 5) {
                    HStack(spacing: 6) {
                        Text("Discord PC")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white.opacity(0.95))

                        if releaseChannel != .stable {
                            Text(releaseChannel.title.uppercased())
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.9))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(discordBlurple.opacity(0.45))
                                )
                        }
                    }

                    Text(subtitleText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255))
                }

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 148, height: 3)

                    Capsule(style: .continuous)
                        .fill(discordBlurple)
                        .frame(width: 56, height: 3)
                        .offset(x: isPulsing ? 92 : 0)
                        .opacity(isPulsing ? 1.0 : 0.65)
                }
                .padding(.top, 2)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

// MARK: - Hardware Stream-Proof Overlay Container (Invisible on iOS Screen Recording & AirPlay)

private struct StreamProofWrapper<Content: View>: UIViewRepresentable {
    let isProtected: Bool
    @ViewBuilder let content: () -> Content

    @MainActor
    final class Coordinator {
        let textField = UITextField()
        let hostingController: UIHostingController<Content>

        init(rootView: Content) {
            self.hostingController = UIHostingController(rootView: rootView)
            self.hostingController.view.backgroundColor = .clear
            self.hostingController.sizingOptions = [.intrinsicContentSize]
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(rootView: content())
    }

    func makeUIView(context: Context) -> UIView {
        let tf = context.coordinator.textField
        // Toggle secure entry ON first so UIKit materializes the protected canvas layer even if isProtected starts false
        tf.isSecureTextEntry = true
        tf.backgroundColor = .clear
        tf.isUserInteractionEnabled = true

        let secureCanvas = tf.subviews.first ?? tf
        tf.isSecureTextEntry = isProtected
        secureCanvas.isUserInteractionEnabled = true
        secureCanvas.backgroundColor = .clear
        secureCanvas.subviews.forEach { $0.removeFromSuperview() }

        let hostView = context.coordinator.hostingController.view!
        hostView.translatesAutoresizingMaskIntoConstraints = false
        secureCanvas.addSubview(hostView)

        NSLayoutConstraint.activate([
            hostView.topAnchor.constraint(equalTo: secureCanvas.topAnchor),
            hostView.bottomAnchor.constraint(equalTo: secureCanvas.bottomAnchor),
            hostView.leadingAnchor.constraint(equalTo: secureCanvas.leadingAnchor),
            hostView.trailingAnchor.constraint(equalTo: secureCanvas.trailingAnchor)
        ])

        return secureCanvas
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.textField.isSecureTextEntry = isProtected
        context.coordinator.hostingController.rootView = content()
        context.coordinator.hostingController.view.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? {
        let target = CGSize(
            width: proposal.width ?? UIView.layoutFittingExpandedSize.width,
            height: proposal.height ?? UIView.layoutFittingExpandedSize.height
        )
        return context.coordinator.hostingController.sizeThatFits(in: target)
    }
}
