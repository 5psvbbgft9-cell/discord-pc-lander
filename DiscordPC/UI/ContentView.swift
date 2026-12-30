import SwiftUI
import WebKit

struct ContentView: View {
    @StateObject private var controller = DesktopWebController()
    @StateObject private var multiController = CleanMultiWebController()
    @ObservedObject private var preferences: DiscordPreferences
    @ObservedObject private var backgroundManager = DiscordBackgroundManager.shared
    @ObservedObject private var otaUpdater = LanderOTAUpdater.shared

    @State private var webViewRevision: Int = 0
    @State private var hookUIRevision: Int = 0
    @State private var hasMountedHook: Bool = false
    @State private var hookExplicitOpenNonce: Int = 0
    @State private var showControls: Bool = false
    @State private var showQuickZoomBar: Bool = false
    @State private var pillOffset: CGSize = .zero
    @GestureState private var pillDragDelta: CGSize = .zero
    @State private var modalDragOffset: CGFloat = 0
    @State private var stealthHookRectBox = StealthRectBox()
    @State private var draggingQuickZoom: Double? = nil
    // Dual-DC state: DC #1 (Pro Optimizado) + DC #2 (Clean Multi simultáneo sin cortes)
    @State private var activeDC: Int = 1
    @State private var isMultiMounted: Bool = false
    @State private var dc1RemoteMuted: Bool = false
    @State private var dualPillOffset: CGSize = .zero
    @GestureState private var dualPillDragDelta: CGSize = .zero

    private var isHookOverlayVisible: Bool {
        activeDC == 1 && preferences.hookVisible && !controller.isLoading && controller.loadError == nil
    }

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)
    private let quickZoomPresets: [Int] = [10, 25, 45, 65, 100, 150, 250, 500]
    private let monitorPresets: [(label: String, width: Double)] = [
        ("HD", 1280),
        ("1080p", 1920),
        ("2K", 2560),
        ("3K", 3200),
        ("4K", 3840),
        ("5K", 5120)
    ]

    @MainActor
    init() {
        self._preferences = ObservedObject(wrappedValue: DiscordPreferences.shared)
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

    private var multiPopupSheetPresented: Binding<Bool> {
        Binding(
            get: { multiController.popupWebView != nil },
            set: { isPresented in
                if !isPresented {
                    multiController.dismissPopup()
                }
            }
        )
    }

    private var liveZoomBinding: Binding<Double> {
        Binding(
            get: {
                draggingQuickZoom ?? (preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom)
            },
            set: { newValue in
                let clamped = min(max(newValue, 0.01), 5.00)
                draggingQuickZoom = clamped
                controller.previewZoomLive(widthZoom: clamped, heightZoom: clamped)
            }
        )
    }

    var body: some View {
        ZStack {
            if activeDC == 1 {
                DiscordBackgroundLayer(preferences: preferences, manager: backgroundManager)
            }

            // DC #2 (Clean Multi): mounted permanently once opened, ALWAYS opacity(1) so WebKit
            // NEVER pauses or cuts out DC #2 audio while you use DC #1!
            if isMultiMounted {
                ZStack {
                    CleanMultiWebView(
                        controller: multiController,
                        releaseChannel: preferences.releaseChannel
                    )
                    .id("clean-multi-\(otaUpdater.otaRevision)")
                    .ignoresSafeArea(.container, edges: [.bottom, .horizontal])
                    .ignoresSafeArea(.keyboard, edges: .all)

                    if activeDC == 2 && multiController.isLoading && multiController.loadError == nil {
                        VStack(spacing: 12) {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(discordGreen)
                                .scaleEffect(1.15)
                            Text("Cargando DC 2 (Multi Limpio)...")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.85))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(discordDarkBG.ignoresSafeArea())
                    }

                    if activeDC == 2, let multiErr = multiController.loadError {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(discordRed)
                            Text(multiErr)
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.8))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                            Button("Reintentar DC 2") {
                                multiController.reload()
                            }
                            .font(.system(size: 13, weight: .bold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(discordGreen))
                            .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(discordDarkBG.opacity(0.95).ignoresSafeArea())
                    }
                }
                .ignoresSafeArea(.keyboard, edges: .all)
                .allowsHitTesting(activeDC == 2)
                .zIndex(activeDC == 2 ? 2 : 1)
            }

            // DC #1 (Principal Optimizado — todas las opciones y hook intactos, opacity 1 ALWAYS)
            VStack(spacing: 0) {
                DesktopWebView(
                    controller: controller,
                    scaleMode: preferences.scaleMode,
                    customZoom: preferences.customZoom,
                    customZoomHeight: preferences.customZoomHeight,
                    releaseChannel: preferences.releaseChannel,
                    equicordEnabled: preferences.equicordEnabled,
                    hookEnabled: preferences.hookEnabled,
                    fullDesktopNativeShim: preferences.fullDesktopNativeShim,
                    onOpenControls: {
                        openControlsSheet()
                    },
                    onToggleZoomPill: {
                        toggleFloatingZoomPill()
                    },
                    onRequireWebViewReload: {
                        webViewRevision += 1
                    }
                )
                .id(webViewIdentity)
                .ignoresSafeArea(.container, edges: [.bottom, .horizontal])
                .ignoresSafeArea(.keyboard, edges: .all)
            }
            .ignoresSafeArea(.keyboard, edges: .all)
            .allowsHitTesting(activeDC == 1)
            .zIndex(activeDC == 1 ? 2 : 1)

            if activeDC == 1 && controller.isLoading && controller.loadError == nil {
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

            if otaUpdater.pendingReloadAfterSilentOTA && !controller.isLoading && controller.loadError == nil {
                VStack {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        otaUpdater.applyPendingSilentUpdateNow()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(discordGreen)
                            Text("OTA v\(otaUpdater.pendingReloadVersion) lista · Tocar para aplicar")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule(style: .continuous)
                                .fill(discordSurface.opacity(0.95))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(discordGreen.opacity(0.55), lineWidth: 1)
                                )
                        )
                        .shadow(color: .black.opacity(0.45), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 10)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(55)
            }

            if activeDC == 1, let errorMessage = controller.loadError {
                errorOverlay(message: errorMessage)
                    .transition(.opacity)
                    .zIndex(30)
            }

            if activeDC == 1 && preferences.showOverlayHUD && !controller.isLoading && controller.loadError == nil {
                SecureStealthOverlay(
                    passThroughTransparent: true,
                    isProtected: preferences.streamProofMode
                ) {
                    DiscordOverlayHUDView(
                        controller: controller,
                        onOpenControls: {
                            openControlsSheet()
                        }
                    )
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .zIndex(40)
            }

            if preferences.hookEnabled && (hasMountedHook || isHookOverlayVisible) {
                SecureStealthOverlay(
                    passThroughTransparent: true,
                    isProtected: preferences.streamProofMode,
                    clipAllHitsToRects: true,
                    externalRectBox: stealthHookRectBox
                ) {
                    StealthHookWebView(
                        controller: controller,
                        rectBox: stealthHookRectBox,
                        hookScale: preferences.hookScale,
                        isVisible: isHookOverlayVisible,
                        openNonce: hookExplicitOpenNonce
                    )
                    .id("stealth-hook-\(hookUIRevision)")
                }
                .ignoresSafeArea()
                .opacity(isHookOverlayVisible ? 1 : 0)
                .allowsHitTesting(isHookOverlayVisible)
                .zIndex(5000)
            }

            if activeDC == 1 && preferences.showFloatingControlPill {
                SecureStealthOverlay(
                    passThroughTransparent: true,
                    isProtected: preferences.streamProofMode
                ) {
                    floatingControlPillOverlay
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .zIndex(9999)
            }

            if activeDC == 1 && controller.isKeyboardVisible {
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            controller.dismissKeyboard()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "keyboard.chevron.compact.down")
                                    .font(.system(size: 13, weight: .bold))
                                Text("Cerrar")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.black.opacity(0.78))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(Color.white.opacity(0.24), lineWidth: 1)
                                    )
                            )
                        }
                        .padding(.top, 10)
                        .padding(.trailing, 14)
                    }
                    Spacer()
                }
                .ignoresSafeArea(.keyboard, edges: .all)
                .transition(.opacity)
                .zIndex(9997)
            }

            if !controller.isLoading || isMultiMounted {
                SecureStealthOverlay(
                    passThroughTransparent: true,
                    isProtected: preferences.streamProofMode
                ) {
                    dualDCSwitcherOverlay
                }
                .ignoresSafeArea()
                .zIndex(9998)
            }

            if showControls {
                SecureStealthOverlay(
                    passThroughTransparent: false,
                    isProtected: preferences.streamProofMode
                ) {
                    stealthControlCenterModal
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .zIndex(10000)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .all)
        .animation(.easeOut(duration: 0.15), value: controller.isLoading)
        .animation(.easeInOut(duration: 0.2), value: controller.loadError != nil)
        .animation(.easeInOut(duration: 0.18), value: preferences.showOverlayHUD)
        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: showQuickZoomBar)
        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: preferences.showFloatingControlPill)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: showControls)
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
        .onReceive(NotificationCenter.default.publisher(for: .discordKrispDidChange)) { _ in
            controller.pushKrispUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            if !isHookOverlayVisible && hasMountedHook {
                hasMountedHook = false
                stealthHookRectBox.globalRects = []
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordHookVisibilityDidChange)) { _ in
            if preferences.hookVisible {
                hasMountedHook = true
                hookExplicitOpenNonce += 1
            } else {
                stealthHookRectBox.globalRects = []
            }
            controller.pushHookVisibilityUpdate()
        }
        .onChange(of: isHookOverlayVisible) { _, visible in
            if visible {
                hasMountedHook = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordStreamModeDidChange)) { _ in
            controller.pushHookStreamModeUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordAudioRouteDidChange)) { _ in
            controller.pushAudioRouteUpdate(switchLiveMic: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordRemoteVoiceBoostDidChange)) { _ in
            controller.pushRemoteVoiceBoostUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordSafeAreaPrefDidChange)) { _ in
            controller.applyZoom()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordTitlebarPrefDidChange)) { _ in
            controller.pushDesktopTitlebarUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordThemeDidChange)) { _ in
            controller.pushDiscordThemeUpdate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .discordDeviceDidShake)) { _ in
            openControlsSheet()
        }
        .onChange(of: otaUpdater.otaRevision) { _, _ in
            webViewRevision += 1
            hookUIRevision += 1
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
        .sheet(isPresented: multiPopupSheetPresented) {
            if let popup = multiController.popupWebView {
                NavigationStack {
                    PopupWebViewSheet(webView: popup)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle(popup.url?.host ?? "DC 2 Multi")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackground(discordDarkBG, for: .navigationBar)
                        .toolbarBackground(.visible, for: .navigationBar)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Listo") {
                                    multiController.dismissPopup()
                                }
                                .fontWeight(.semibold)
                            }
                        }
                }
                .preferredColorScheme(.dark)
                .tint(discordGreen)
            }
        }
    }

    // MARK: - Windows Discord PC Titlebar (Authentic — □ × Caption Controls)

    // MARK: - Hardware-Invisible Control Center Modal

    private var stealthControlCenterModal: some View {
        GeometryReader { geo in
            let maxCardWidth = max(0, min(geo.size.width - 16, 560))
            let maxCardHeight = max(0, min(geo.size.height - max(geo.safeAreaInsets.top, 24) - 24, 760))

            ZStack(alignment: .bottom) {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
                    .onTapGesture {
                        closeControlsSheet()
                    }

                VStack(spacing: 0) {
                    // Drag handle bar
                    VStack(spacing: 0) {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.28))
                            .frame(width: 40, height: 4)
                            .padding(.top, 9)
                            .padding(.bottom, 6)
                    }
                    .frame(maxWidth: .infinity)
                    .background(discordDarkBG)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { value in
                                modalDragOffset = max(0, value.translation.height)
                            }
                            .onEnded { value in
                                if value.translation.height > 90 || value.predictedEndTranslation.height > 180 {
                                    closeControlsSheet()
                                } else {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                        modalDragOffset = 0
                                    }
                                }
                            }
                    )

                    ControlCenterSheet(
                        preferences: preferences,
                        controller: controller,
                        onRequireWebViewReload: {
                            webViewRevision += 1
                            hookUIRevision += 1
                        },
                        onClose: {
                            closeControlsSheet()
                        }
                    )
                }
                .frame(width: maxCardWidth, height: maxCardHeight)
                .background(discordDarkBG)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.65), radius: 28, x: 0, y: 12)
                .offset(y: modalDragOffset)
                .padding(.bottom, max(geo.safeAreaInsets.bottom, 10))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        let z = draggingQuickZoom ?? (preferences.scaleMode == .custom ? preferences.customZoom : controller.currentZoom)
        return Int(round(min(max(z, 0.01), 5.00) * 100.0))
    }

    private func stepZoom(by delta: Double) {
        DiscordUtilsModule.shared.triggerLightHaptic()
        draggingQuickZoom = nil
        controller.adjustZoomSmooth(delta: delta)
    }

    private var floatingControlPillOverlay: some View {
        let livePillOffset = CGSize(
            width: pillOffset.width + pillDragDelta.width,
            height: pillOffset.height + pillDragDelta.height
        )
        return VStack(alignment: .trailing, spacing: 8) {
            HStack {
                Spacer()
                floatingPillBody
                    .fixedSize()
                    .stealthInteractiveHitArea(offset: livePillOffset)
                    .offset(x: livePillOffset.width, y: livePillOffset.height)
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
                quickZoomCardBody
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 340)
                    .stealthInteractiveHitArea()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            Spacer()
        }
        .padding(.top, 8)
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
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    draggingQuickZoom = nil
                    controller.applyCurvedMonitorPreset()
                } label: {
                    VStack(spacing: 1) {
                        Text("Curvo")
                            .font(.system(size: 10, weight: .heavy))
                        Text("21:9")
                            .font(.system(size: 8, weight: .semibold, design: .monospaced))
                            .opacity(0.8)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(discordGreen.opacity(0.85))
                    )
                }
                .buttonStyle(.plain)

                ForEach(monitorPresets, id: \.label) { preset in
                    let isNear = abs(controller.effectiveDesktopWidth - Int(preset.width)) < 90
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        draggingQuickZoom = nil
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
                Slider(value: liveZoomBinding, in: 0.01...5.00, step: 0.01) { editing in
                    if !editing {
                        let finalZoom = draggingQuickZoom ?? liveZoomBinding.wrappedValue
                        draggingQuickZoom = nil
                        controller.commitZoom(widthZoom: finalZoom, heightZoom: finalZoom)
                    }
                }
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
                            draggingQuickZoom = nil
                            controller.commitZoom(Double(pct) / 100.0)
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

    // MARK: - Dual-DC Switcher (DC 1 Pro Optimizado <-> DC 2 Multi Limpio Sin Cortes)

    private var dualDCSwitcherOverlay: some View {
        let liveOffset = CGSize(
            width: dualPillOffset.width + dualPillDragDelta.width,
            height: dualPillOffset.height + dualPillDragDelta.height
        )
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                dualDCSwitcherBody
                    .fixedSize()
                    .stealthInteractiveHitArea(offset: liveOffset)
                    .offset(x: liveOffset.width, y: liveOffset.height)
                    .gesture(
                        DragGesture(minimumDistance: 6)
                            .updating($dualPillDragDelta) { value, state, _ in
                                state = value.translation
                            }
                            .onEnded { value in
                                dualPillOffset.width += value.translation.width
                                dualPillOffset.height += value.translation.height
                            }
                    )
                Spacer()
            }
            Spacer()
        }
        .padding(.top, 8)
        .padding(.leading, 10)
        .padding(.trailing, 10)
    }

    private var dualDCSwitcherBody: some View {
        HStack(spacing: 4) {
            Button {
                switchToDC(1)
            } label: {
                Text("DC 1")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(activeDC == 1 ? .white : .white.opacity(0.72))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(activeDC == 1 ? discordBlurple : Color.white.opacity(0.08))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cambiar a Discord 1 principal")

            Button {
                switchToDC(2)
            } label: {
                HStack(spacing: 4) {
                    if isMultiMounted {
                        Circle()
                            .fill(discordGreen)
                            .frame(width: 6, height: 6)
                    }
                    Text(isMultiMounted ? "DC 2" : "+DC 2")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(activeDC == 2 ? .white : .white.opacity(0.82))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(activeDC == 2 ? discordGreen : Color.white.opacity(0.08))
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cambiar a Discord 2 Multi limpio")

            if isMultiMounted {
                Button {
                    toggleDC1RemoteMute()
                } label: {
                    Image(systemName: dc1RemoteMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(dc1RemoteMuted ? .white : .white.opacity(0.88))
                        .frame(width: 24, height: 24)
                        .background(
                            Circle()
                                .fill(dc1RemoteMuted ? discordRed : Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dc1RemoteMuted ? "Activar audio remoto de DC 1" : "Silenciar audio remoto de DC 1 para escuchar solo DC 2")
            }

            if activeDC == 2 && isMultiMounted {
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    multiController.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 22, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Recargar DC 2 Multi")

                Button {
                    closeDC2Multi()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 22, height: 24)
                        .background(Circle().fill(discordRed.opacity(0.85)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar DC 2 Multi y liberar RAM")
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(discordSurface.opacity(0.95))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke((activeDC == 2 ? discordGreen : discordBlurple).opacity(0.55), lineWidth: 1.2)
                )
        )
        .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 4)
    }

    private func switchToDC(_ target: Int) {
        DiscordUtilsModule.shared.triggerLightHaptic()
        if target == 2 {
            if !isMultiMounted {
                isMultiMounted = true
            }
            activeDC = 2
            showQuickZoomBar = false
            controller.setDualDCBackgroundMode(true)
            multiController.setBackgroundMode(false)
            multiController.ensureAudioAlive()
        } else {
            activeDC = 1
            controller.setDualDCBackgroundMode(false)
            if isMultiMounted {
                multiController.setBackgroundMode(true)
                multiController.ensureAudioAlive()
            }
        }
    }

    private func toggleDC1RemoteMute() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        dc1RemoteMuted.toggle()
        controller.setDualDCRemoteMuted(dc1RemoteMuted)
    }

    private func closeDC2Multi() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        activeDC = 1
        isMultiMounted = false
        controller.setDualDCBackgroundMode(false)
        if dc1RemoteMuted {
            dc1RemoteMuted = false
            controller.setDualDCRemoteMuted(false)
        }
    }

    // MARK: - Helpers

    private func openControlsSheet() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        if let pending = draggingQuickZoom {
            draggingQuickZoom = nil
            controller.commitZoom(pending)
        }
        showQuickZoomBar = false
        modalDragOffset = 0
        showControls = true
    }

    private func closeControlsSheet() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        modalDragOffset = 0
        showControls = false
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

// MARK: - Authentic Discord PC Launch Splash

private struct DiscordClydeShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Official Discord Clyde proportions (127.14 x 96.36) scaled into rect with even-odd eyes
        let sx = rect.width / 127.14
        let sy = rect.height / 96.36
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }

        var path = Path()
        path.move(to: pt(107.7, 8.07))
        path.addCurve(to: pt(81.53, 0.0), control1: pt(99.5, 4.3), control2: pt(90.7, 1.56))
        path.addCurve(to: pt(78.19, 6.86), control1: pt(80.4, 2.02), control2: pt(79.13, 4.72))
        path.addCurve(to: pt(48.94, 6.86), control1: pt(68.45, 5.4), control2: pt(58.68, 5.4))
        path.addCurve(to: pt(45.55, 0.0), control1: pt(48.0, 4.72), control2: pt(46.7, 2.02))
        path.addCurve(to: pt(19.37, 8.09), control1: pt(36.38, 1.57), control2: pt(27.58, 4.31))
        path.addCurve(to: pt(2.69, 73.17), control1: pt(2.7, 32.97), control2: pt(-1.82, 57.24))
        path.addCurve(to: pt(34.77, 89.42), control1: pt(13.52, 81.16), control2: pt(24.02, 86.02))
        path.addCurve(to: pt(41.64, 78.26), control1: pt(37.24, 86.05), control2: pt(39.44, 82.46))
        path.addCurve(to: pt(30.82, 73.06), control1: pt(37.86, 76.84), control2: pt(34.25, 75.09))
        path.addCurve(to: pt(33.48, 70.98), control1: pt(31.73, 72.39), control2: pt(32.62, 71.7))
        path.addCurve(to: pt(93.66, 70.98), control1: pt(54.35, 80.58), control2: pt(76.96, 80.58))
        path.addCurve(to: pt(96.32, 73.06), control1: pt(94.53, 71.7), control2: pt(95.41, 72.39))
        path.addCurve(to: pt(85.48, 78.27), control1: pt(92.88, 75.1), control2: pt(89.26, 76.84))
        path.addCurve(to: pt(92.35, 89.43), control1: pt(87.68, 82.47), control2: pt(89.88, 86.06))
        path.addCurve(to: pt(124.45, 73.18), control1: pt(103.11, 86.02), control2: pt(113.62, 81.16))
        path.addCurve(to: pt(107.7, 8.07), control1: pt(129.74, 49.06), control2: pt(121.62, 24.99))
        path.closeSubpath()

        // Left eye cutout
        path.addEllipse(in: CGRect(
            x: rect.minX + 32.1 * sx,
            y: rect.minY + 41.2 * sy,
            width: 21.0 * sx,
            height: 23.0 * sy
        ))
        // Right eye cutout
        path.addEllipse(in: CGRect(
            x: rect.minX + 74.0 * sx,
            y: rect.minY + 41.2 * sy,
            width: 21.0 * sx,
            height: 23.0 * sy
        ))
        return path
    }
}

private struct DesktopLaunchSplash: View {
    let releaseChannel: DiscordReleaseChannel
    let equicordEnabled: Bool
    let fullDesktopNativeShim: Bool
    let discordDarkBG: Color
    let discordBlurple: Color

    @State private var isAnimating: Bool = false

    var body: some View {
        ZStack {
            discordDarkBG.ignoresSafeArea()

            VStack(spacing: 22) {
                DiscordClydeShape()
                    .fill(
                        Color(red: 219 / 255, green: 222 / 255, blue: 225 / 255),
                        style: FillStyle(eoFill: true)
                    )
                    .frame(width: 68, height: 52)
                    .scaleEffect(isAnimating ? 1.04 : 0.96)
                    .offset(y: isAnimating ? -3 : 3)
                    .opacity(isAnimating ? 0.96 : 0.78)

                VStack(spacing: 6) {
                    Text("INICIANDO...")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.6)
                        .foregroundColor(Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255))

                    Text("Discord PC · v12.16 Pro")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255).opacity(0.65))
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}
