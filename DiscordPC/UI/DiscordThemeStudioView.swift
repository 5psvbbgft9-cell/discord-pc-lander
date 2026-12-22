import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct StudioKnobControl: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let defaultValue: Double
    let unit: String
    let formatMultiplier: Double
    let decimals: Int
    let accentColor: Color

    @State private var dragStartValue: Double? = nil

    private var normalized: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    private var formattedValue: String {
        let display = value * formatMultiplier
        if decimals == 0 {
            return "\(Int(round(display)))\(unit)"
        }
        return String(format: "%.\(decimals)f\(unit)", display)
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 5)
                    .frame(width: 58, height: 58)

                Circle()
                    .trim(from: 0.125, to: 0.125 + 0.75 * normalized)
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .frame(width: 58, height: 58)
                    .rotationEffect(.degrees(90))

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 46 / 255, green: 49 / 255, blue: 58 / 255),
                                Color(red: 22 / 255, green: 24 / 255, blue: 30 / 255)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.45), radius: 4, y: 2)

                // Rotary pointer tick
                Capsule()
                    .fill(accentColor)
                    .frame(width: 2.5, height: 11)
                    .offset(y: -13)
                    .rotationEffect(.degrees(-135 + 270 * normalized))

                Text(formattedValue)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { gesture in
                        if dragStartValue == nil {
                            dragStartValue = value
                            DiscordUtilsModule.shared.triggerLightHaptic()
                        }
                        let start = dragStartValue ?? value
                        let span = range.upperBound - range.lowerBound
                        let delta = Double((-gesture.translation.height + gesture.translation.width * 0.45) / 150.0) * span
                        value = min(max(start + delta, range.lowerBound), range.upperBound)
                    }
                    .onEnded { _ in
                        dragStartValue = nil
                        DiscordUtilsModule.shared.triggerLightHaptic()
                    }
            )
            .onTapGesture(count: 2) {
                DiscordUtilsModule.shared.triggerLightHaptic()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    value = defaultValue
                }
            }

            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.88))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }
}

struct DiscordThemeStudioSheet: View {
    @ObservedObject var preferences: DiscordPreferences
    @ObservedObject private var bgManager = DiscordBackgroundManager.shared

    @Environment(\.dismiss) private var dismiss

    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showFileImporter: Bool = false
    @State private var urlDraft: String = ""

    private let discordDarkBG = Color(red: 22 / 255, green: 24 / 255, blue: 30 / 255)
    private let discordSurface = Color(red: 34 / 255, green: 36 / 255, blue: 44 / 255)

    private var accentColor: Color {
        Color(hexString: preferences.bgAccentHex, fallback: Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255))
    }

    private var baseColorBinding: Binding<Color> {
        Binding(
            get: { Color(hexString: preferences.bgBaseHex) },
            set: { preferences.bgBaseHex = $0.toHexString() }
        )
    }

    private var accentColorBinding: Binding<Color> {
        Binding(
            get: { Color(hexString: preferences.bgAccentHex) },
            set: { preferences.bgAccentHex = $0.toHexString() }
        )
    }

    private var tintColorBinding: Binding<Color> {
        Binding(
            get: { Color(hexString: preferences.bgTintHex) },
            set: { preferences.bgTintHex = $0.toHexString() }
        )
    }

    private var borderColorBinding: Binding<Color> {
        Binding(
            get: { Color(hexString: preferences.bgBorderHex) },
            set: { preferences.bgBorderHex = $0.toHexString() }
        )
    }

    private var transparencyRevealBinding: Binding<Double> {
        Binding(
            get: { 1.0 - preferences.bgPanelOpacity },
            set: { newReveal in
                preferences.bgPanelOpacity = min(max(1.0 - newReveal, 0.08), 0.96)
            }
        )
    }

    private let presets = ["Cristal Pro", "Cyber Neon", "Crimson Dark", "Esmeralda", "Banner Limpio"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    livePreviewCard

                    modeAndPresetsSection

                    mediaSourceSection

                    studioKnobsSection

                    colorsSection

                    framingAndMotionSection
                }
                .padding(14)
            }
            .background(discordDarkBG.ignoresSafeArea())
            .navigationTitle("Banner y Fondo Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(discordDarkBG, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Restablecer") {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        bgManager.clearMedia(disableBackground: false)
                        preferences.resetBackgroundDefaults()
                        urlDraft = ""
                    }
                    .foregroundColor(.red.opacity(0.9))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundColor(accentColor)
                }
            }
            .onAppear {
                urlDraft = preferences.bgRemoteURL
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await handlePhotoPickerItem(newItem)
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.image, .gif, .movie, .mpeg4Movie, .quickTimeMovie],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let first = urls.first {
                        bgManager.importPickedFile(at: first)
                    }
                case .failure(let err):
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    print("[BackgroundStudio] File import failed: \(err.localizedDescription)")
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(accentColor)
    }

    private var livePreviewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                DiscordBackgroundLayer(preferences: preferences, manager: bgManager)
                    .frame(height: 158)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Simulated Discord Glass Layout preview
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(hexString: preferences.bgBaseHex).opacity(preferences.bgPanelOpacity * 0.65))
                        .frame(width: 28)
                        .overlay(
                            VStack(spacing: 6) {
                                Circle().fill(accentColor).frame(width: 14, height: 14)
                                Circle().fill(Color.white.opacity(0.25)).frame(width: 12, height: 12)
                                Circle().fill(Color.white.opacity(0.2)).frame(width: 12, height: 12)
                            }
                            .padding(.top, 8),
                            alignment: .top
                        )

                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(hexString: preferences.bgBaseHex).opacity(preferences.bgPanelOpacity * 0.80))
                        .frame(width: 78)
                        .overlay(
                            VStack(alignment: .leading, spacing: 5) {
                                Text("# general")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 2)
                                    .background(accentColor.opacity(0.32))
                                    .cornerRadius(4)
                                Text("# llamadas")
                                    .font(.system(size: 8))
                                    .foregroundColor(.white.opacity(0.68))
                                Spacer()
                            }
                            .padding(6),
                            alignment: .topLeading
                        )

                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(hexString: preferences.bgBaseHex).opacity(preferences.bgPanelOpacity))
                        .overlay(
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Vista Previa en Vivo")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(.white)
                                    Spacer()
                                    Text(preferences.bgDisplayMode.title)
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(accentColor.opacity(0.3))
                                        .cornerRadius(4)
                                }
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color(hexString: preferences.bgBaseHex).opacity(preferences.bgCardOpacity))
                                    .frame(height: 28)
                                    .overlay(
                                        HStack(spacing: 6) {
                                            Circle().fill(accentColor).frame(width: 14, height: 14)
                                            VStack(alignment: .leading, spacing: 2) {
                                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.65)).frame(width: 58, height: 4)
                                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.30)).frame(width: 92, height: 4)
                                            }
                                            Spacer()
                                        }
                                        .padding(.horizontal, 6)
                                    )
                                Spacer()
                            }
                            .padding(8)
                        )
                }
                .padding(10)
                .frame(height: 158)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color(hexString: preferences.bgBorderHex).opacity(preferences.bgBorderOpacity + 0.12), lineWidth: 1)
            )

            Text(bgManager.statusMessage)
                .font(.caption2)
                .foregroundColor(.white.opacity(0.72))
        }
    }

    private var modeAndPresetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Modo del Fondo / Banner")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white.opacity(0.85))

            Picker("Modo", selection: $preferences.bgDisplayMode) {
                ForEach(DiscordBackgroundDisplayMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            preferences.applyBackgroundPreset(preset)
                        } label: {
                            Text(preset)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(preferences.bgPresetName == preset ? accentColor.opacity(0.32) : discordSurface)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(preferences.bgPresetName == preset ? accentColor : Color.white.opacity(0.1), lineWidth: 1)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(discordSurface))
    }

    private var mediaSourceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Subir Banner, Imagen, GIF o Video")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                if bgManager.isBusy {
                    ProgressView().scaleEffect(0.75)
                }
            }

            HStack(spacing: 8) {
                PhotosPicker(
                    selection: $selectedPhotoItem,
                    matching: .any(of: [.images, .videos]),
                    photoLibrary: .shared()
                ) {
                    Label("Galería (Foto / Video)", systemImage: "photo.on.rectangle.angled")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(accentColor))
                }

                Button {
                    showFileImporter = true
                } label: {
                    Label("Archivos (GIF/MP4)", systemImage: "folder.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(discordDarkBG))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                TextField("URL directa (.jpg, .gif, .mp4...)", text: $urlDraft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))

                Button("Usar") {
                    bgManager.applyRemoteURL(urlDraft)
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(accentColor))
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                if bgManager.activeVideoURL != nil {
                    Button {
                        preferences.bgVideoPaused.toggle()
                    } label: {
                        Label(preferences.bgVideoPaused ? "Reanudar" : "Pausar Video", systemImage: preferences.bgVideoPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    bgManager.clearMedia(disableBackground: false)
                } label: {
                    Label("Quitar Imagen / Video", systemImage: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.red.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(discordDarkBG))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(discordSurface))
    }

    private var studioKnobsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Perillas de Estudio (Arrastra ↕ · Doble toque = reset)")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.white.opacity(0.88))
                Spacer()
            }

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8)
            ], spacing: 8) {
                StudioKnobControl(
                    title: "Ver Más Fondo",
                    value: transparencyRevealBinding,
                    range: 0.04...0.92,
                    defaultValue: 0.32,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Opacidad Medio",
                    value: $preferences.bgOpacity,
                    range: 0.0...1.0,
                    defaultValue: 0.86,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Contraste",
                    value: $preferences.bgContrast,
                    range: 0.50...2.00,
                    defaultValue: 1.08,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Brillo",
                    value: $preferences.bgBrightness,
                    range: 0.20...1.80,
                    defaultValue: 0.92,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Saturación",
                    value: $preferences.bgSaturation,
                    range: 0.00...2.00,
                    defaultValue: 1.12,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Desenfoque",
                    value: $preferences.bgBlur,
                    range: 0.0...32.0,
                    defaultValue: 0.0,
                    unit: "px",
                    formatMultiplier: 1.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Tinte Color",
                    value: $preferences.bgTintOpacity,
                    range: 0.0...0.85,
                    defaultValue: 0.14,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: Color(hexString: preferences.bgTintHex)
                )
                StudioKnobControl(
                    title: "Matiz (Hue)",
                    value: $preferences.bgHueDegrees,
                    range: -180.0...180.0,
                    defaultValue: 0.0,
                    unit: "°",
                    formatMultiplier: 1.0,
                    decimals: 0,
                    accentColor: accentColor
                )
                StudioKnobControl(
                    title: "Viñeta",
                    value: $preferences.bgVignette,
                    range: 0.0...1.0,
                    defaultValue: 0.28,
                    unit: "%",
                    formatMultiplier: 100.0,
                    decimals: 0,
                    accentColor: accentColor
                )
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(discordSurface))
    }

    private var colorsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Colores y Cristal de Discord")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white.opacity(0.85))

            HStack {
                ColorPicker("Color Base Paneles", selection: baseColorBinding, supportsOpacity: false)
                    .font(.caption)
            }
            HStack {
                ColorPicker("Color de Acento", selection: accentColorBinding, supportsOpacity: false)
                    .font(.caption)
            }
            HStack {
                ColorPicker("Color de Tinte Fondo", selection: tintColorBinding, supportsOpacity: false)
                    .font(.caption)
            }
            HStack {
                ColorPicker("Bordes Cristal", selection: borderColorBinding, supportsOpacity: false)
                    .font(.caption)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Opacidad de Tarjetas y Mensajes")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    Text("\(Int(round(preferences.bgCardOpacity * 100)))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(accentColor)
                }
                Slider(value: $preferences.bgCardOpacity, in: 0.04...0.90, step: 0.01)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(discordSurface))
    }

    private var framingAndMotionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Encuadre, Banner y Movimiento")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white.opacity(0.85))

            Picker("Ajuste", selection: $preferences.bgFitMode) {
                ForEach(DiscordBackgroundFitMode.allCases) { fit in
                    Text(fit.title).tag(fit)
                }
            }
            .pickerStyle(.segmented)

            if preferences.bgDisplayMode == .banner {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Altura del Banner Superior")
                            .font(.caption2)
                        Spacer()
                        Text("\(Int(round(preferences.bgBannerHeight))) px")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(accentColor)
                    }
                    Slider(value: $preferences.bgBannerHeight, in: 100...460, step: 5)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Zoom Fondo")
                        .font(.caption2)
                    Spacer()
                    Text(String(format: "%.2fx", preferences.bgZoom))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                }
                Slider(value: $preferences.bgZoom, in: 1.0...2.5, step: 0.02)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Posición Horizontal / Vertical")
                        .font(.caption2)
                    Spacer()
                    Text("\(Int(round(preferences.bgOffsetX * 100)))% · \(Int(round(preferences.bgOffsetY * 100)))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                }
                Slider(value: $preferences.bgOffsetX, in: -0.5...0.5, step: 0.01)
                Slider(value: $preferences.bgOffsetY, in: -0.5...0.5, step: 0.01)
            }

            if bgManager.activeVideoURL != nil {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Velocidad de Video")
                            .font(.caption2)
                        Spacer()
                        Text(String(format: "%.2fx", preferences.bgVideoSpeed))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    Slider(value: $preferences.bgVideoSpeed, in: 0.25...2.0, step: 0.05)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(discordSurface))
    }

    private func handlePhotoPickerItem(_ item: PhotosPickerItem) async {
        // Handle Video first if supported content type is movie
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            if let movie = try? await item.loadTransferable(type: PickedMovieTransferable.self) {
                bgManager.importPickedVideoFile(at: movie.url, ext: movie.ext)
                return
            }
        }
        if let data = try? await item.loadTransferable(type: Data.self) {
            let isGif = item.supportedContentTypes.contains(where: { $0.conforms(to: .gif) })
            bgManager.importImageData(data, suggestedExtension: isGif ? "gif" : "jpg")
        }
    }
}

private struct PickedMovieTransferable: Transferable {
    let url: URL
    let ext: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent("picked_\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: tmp)
            return Self(url: tmp, ext: ext)
        }
    }
}
