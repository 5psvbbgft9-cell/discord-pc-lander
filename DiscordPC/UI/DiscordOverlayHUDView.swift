import Combine
import QuartzCore
import SwiftUI

// MARK: - OverlayHUDMetrics (CADisplayLink FPS + RAM Telemetry)

@MainActor
private final class DisplayLinkProxy: NSObject {
    weak var owner: OverlayHUDMetrics?

    init(owner: OverlayHUDMetrics) {
        self.owner = owner
    }

    @objc func step(_ link: CADisplayLink) {
        owner?.handleFrame(link)
    }
}

private final class OverlayCleanupBox {
    var displayLink: CADisplayLink?
    var memoryTimer: Timer?

    func invalidate() {
        displayLink?.invalidate()
        displayLink = nil
        memoryTimer?.invalidate()
        memoryTimer = nil
    }

    deinit {
        displayLink?.invalidate()
        memoryTimer?.invalidate()
    }
}

@MainActor
private final class OverlayHUDMetrics: ObservableObject {
    @Published private(set) var currentFPS: Int = 60
    @Published private(set) var maxRefreshRate: Int = 60
    @Published private(set) var memoryUsageMB: Double = 0

    private let cleanup = OverlayCleanupBox()
    private var frameCount: Int = 0
    private var windowStartTimestamp: CFTimeInterval = 0
    private var isRunning: Bool = false

    func start() {
        guard !isRunning else { return }
        isRunning = true
        frameCount = 0
        windowStartTimestamp = 0

        let proxy = DisplayLinkProxy(owner: self)
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.step(_:)))
        link.add(to: .main, forMode: .common)
        cleanup.displayLink = link

        refreshMemory()
        let timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshMemory()
            }
        }
        cleanup.memoryTimer = timer

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_overlay2",
            status: .active,
            detail: "HUD nativo activo (ProMotion 120Hz CADisplayLink)"
        )
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        cleanup.invalidate()

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_overlay2",
            status: .standby,
            detail: "HUD oculto en espera"
        )
    }

    fileprivate func handleFrame(_ link: CADisplayLink) {
        let frameDuration = link.targetTimestamp - link.timestamp
        if frameDuration > 0.001 {
            let estimatedMax = Int(round(1.0 / frameDuration))
            if estimatedMax >= 30 && estimatedMax <= 240 && estimatedMax != maxRefreshRate {
                maxRefreshRate = estimatedMax
            }
        }

        if windowStartTimestamp == 0 {
            windowStartTimestamp = link.timestamp
            frameCount = 0
            return
        }

        frameCount += 1
        let elapsed = link.timestamp - windowStartTimestamp
        if elapsed >= 0.5 {
            let measured = Int(round(Double(frameCount) / elapsed))
            currentFPS = min(max(measured, 1), max(maxRefreshRate, 120))
            windowStartTimestamp = link.timestamp
            frameCount = 0
        }
    }

    private func refreshMemory() {
        memoryUsageMB = DiscordUtilsModule.shared.currentMemoryUsageMB()
    }
}

// MARK: - DiscordOverlayHUDView

struct DiscordOverlayHUDView: View {
    @ObservedObject var store: DiscordClientStore
    @ObservedObject private var voiceModule: DiscordVoiceModule
    @ObservedObject private var clipsModule: DiscordClipsModule
    @StateObject private var metrics = OverlayHUDMetrics()

    let onOpenQuickSwitcher: () -> Void
    let onOpenControls: () -> Void

    @State private var isExpanded: Bool = true
    @State private var offset: CGSize = CGSize(width: 12, height: 52)
    @State private var dragDelta: CGSize = .zero

    private let discordBG = Color(red: 24 / 255, green: 25 / 255, blue: 28 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)

    @MainActor
    init(
        store: DiscordClientStore,
        onOpenQuickSwitcher: @escaping () -> Void,
        onOpenControls: @escaping () -> Void
    ) {
        self._store = ObservedObject(wrappedValue: store)
        self._voiceModule = ObservedObject(wrappedValue: DiscordVoiceModule.shared)
        self._clipsModule = ObservedObject(wrappedValue: DiscordClipsModule.shared)
        self.onOpenQuickSwitcher = onOpenQuickSwitcher
        self.onOpenControls = onOpenControls
    }

    private var fpsAccentColor: Color {
        if metrics.currentFPS >= 55 {
            return discordGreen
        } else if metrics.currentFPS >= 30 {
            return Color.orange
        } else {
            return discordRed
        }
    }

    private var isVoiceActive: Bool {
        voiceModule.isCallActive || store.activeVoiceChannelID != nil
    }

    private var formattedClipTime: String {
        let mins = clipsModule.recordingSeconds / 60
        let secs = clipsModule.recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var body: some View {
        GeometryReader { geo in
            let currentX = clampedOffset(
                offset.width + dragDelta.width,
                min: 8,
                max: max(8, geo.size.width - (isExpanded ? 286 : 210))
            )
            let currentY = clampedOffset(
                offset.height + dragDelta.height,
                min: 8,
                max: max(8, geo.size.height - (isExpanded ? 112 : 48))
            )

            VStack(alignment: .leading, spacing: 8) {
                telemetryHeaderPill

                if isExpanded {
                    actionButtonsRow
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(discordBG.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(
                                clipsModule.isRecording
                                    ? discordRed.opacity(0.55)
                                    : Color.white.opacity(0.12),
                                lineWidth: 1
                            )
                    )
            )
            .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 6)
            .offset(x: currentX, y: currentY)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragDelta = value.translation
                    }
                    .onEnded { value in
                        let finalX = clampedOffset(
                            offset.width + value.translation.width,
                            min: 8,
                            max: max(8, geo.size.width - (isExpanded ? 286 : 210))
                        )
                        let finalY = clampedOffset(
                            offset.height + value.translation.height,
                            min: 8,
                            max: max(8, geo.size.height - (isExpanded ? 112 : 48))
                        )
                        offset = CGSize(width: finalX, height: finalY)
                        dragDelta = .zero
                    }
            )
            .animation(.easeOut(duration: 0.18), value: isExpanded)
        }
        .onAppear {
            metrics.start()
        }
        .onDisappear {
            metrics.stop()
        }
    }

    // MARK: - Subviews

    private var telemetryHeaderPill: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Circle()
                    .fill(fpsAccentColor)
                    .frame(width: 7, height: 7)

                Text("\(metrics.currentFPS) FPS")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }

            Divider()
                .frame(height: 12)
                .background(Color.white.opacity(0.18))

            Text(String(format: "%.0f MB", metrics.memoryUsageMB))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))

            if store.gatewayPingMs > 0 {
                Divider()
                    .frame(height: 12)
                    .background(Color.white.opacity(0.18))

                Text("\(store.gatewayPingMs)ms")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(store.gatewayPingMs < 150 ? discordGreen : Color.orange)
            }

            if isVoiceActive {
                HStack(spacing: 3) {
                    Image(systemName: "waveform")
                        .font(.system(size: 10, weight: .bold))
                    Text("VOZ")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                }
                .foregroundColor(discordGreen)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    Capsule(style: .continuous)
                        .fill(discordGreen.opacity(0.18))
                )
            }

            if clipsModule.isRecording {
                HStack(spacing: 4) {
                    Circle()
                        .fill(discordRed)
                        .frame(width: 6, height: 6)
                    Text(formattedClipTime)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(discordRed)
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    Capsule(style: .continuous)
                        .fill(discordRed.opacity(0.18))
                )
            }

            Button {
                DiscordUtilsModule.shared.triggerLightHaptic()
                isExpanded.toggle()
            } label: {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.75))
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Compactar Overlay HUD" : "Expandir Overlay HUD")
        }
    }

    private var actionButtonsRow: some View {
        HStack(spacing: 6) {
            hudActionButton(
                title: "Ctrl+K",
                systemImage: "magnifyingglass",
                accent: discordBlurple
            ) {
                onOpenQuickSwitcher()
            }

            hudActionButton(
                title: store.isSelfMuted ? "Muted" : "Mic",
                systemImage: store.isSelfMuted ? "mic.slash.fill" : "mic.fill",
                accent: store.isSelfMuted ? discordRed : (isVoiceActive ? discordGreen : .white.opacity(0.85)),
                highlighted: store.isSelfMuted
            ) {
                store.toggleMute()
            }

            hudActionButton(
                title: store.isSelfDeafened ? "Deaf" : "Audio",
                systemImage: store.isSelfDeafened ? "speaker.slash.fill" : "headphones",
                accent: store.isSelfDeafened ? discordRed : (isVoiceActive ? discordGreen : .white.opacity(0.85)),
                highlighted: store.isSelfDeafened
            ) {
                store.toggleDeafen()
            }

            hudActionButton(
                title: clipsModule.isRecording ? "Parar" : "Clip",
                systemImage: clipsModule.isRecording ? "stop.circle.fill" : "record.circle",
                accent: clipsModule.isRecording ? discordRed : .white.opacity(0.85),
                highlighted: clipsModule.isRecording
            ) {
                clipsModule.toggleRecording()
            }

            hudActionButton(
                title: "Panel",
                systemImage: "slider.horizontal.3",
                accent: discordBlurple
            ) {
                onOpenControls()
            }
        }
    }

    private func hudActionButton(
        title: String,
        systemImage: String,
        accent: Color,
        highlighted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(accent)

                Text(title)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.86))
                    .lineLimit(1)
            }
            .frame(width: 48, height: 38)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(highlighted ? discordRed.opacity(0.22) : discordSurface.opacity(0.9))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(
                                highlighted ? discordRed.opacity(0.5) : Color.white.opacity(0.08),
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func clampedOffset(_ value: CGFloat, min minVal: CGFloat, max maxVal: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, minVal), maxVal)
    }
}
