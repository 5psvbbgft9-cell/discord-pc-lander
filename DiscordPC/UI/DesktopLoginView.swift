import SwiftUI
import UIKit

struct DesktopLoginView: View {
    enum LoginTab: String, CaseIterable, Identifiable {
        case credentials
        case token

        var id: String { rawValue }

        var title: String {
            switch self {
            case .credentials:
                return "Correo y Contraseña"
            case .token:
                return "Token de Discord"
            }
        }
    }

    @ObservedObject var store: DiscordClientStore

    @State private var selectedTab: LoginTab = .credentials
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var showPassword: Bool = false
    @State private var mfaCode: String = ""
    @State private var tokenInput: String = ""
    @State private var showToken: Bool = false
    @State private var rememberInKeychain: Bool = true

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordCardBG = Color(red: 49 / 255, green: 51 / 255, blue: 56 / 255)
    private let discordInputBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordSurface = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)
    private let discordMuted = Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255)

    @MainActor
    init(store: DiscordClientStore) {
        self._store = ObservedObject(wrappedValue: store)
    }

    var body: some View {
        ZStack {
            // Authentic Discord Desktop atmospheric background
            LinearGradient(
                colors: [
                    Color(red: 24 / 255, green: 26 / 255, blue: 38 / 255),
                    discordDarkBG,
                    Color(red: 22 / 255, green: 23 / 255, blue: 27 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(discordBlurple.opacity(0.16))
                .frame(width: 520, height: 520)
                .blur(radius: 90)
                .offset(x: -240, y: -180)
                .allowsHitTesting(false)

            Circle()
                .fill(Color(red: 64 / 255, green: 78 / 255, blue: 237 / 255).opacity(0.12))
                .frame(width: 440, height: 440)
                .blur(radius: 80)
                .offset(x: 260, y: 200)
                .allowsHitTesting(false)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 20) {
                    Spacer(minLength: 28)

                    loginCard

                    engineBadgeFooter

                    Spacer(minLength: 28)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Main Desktop Login Card

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(discordBlurple)
                        .frame(width: 56, height: 56)
                        .shadow(color: discordBlurple.opacity(0.4), radius: 14, x: 0, y: 5)

                    Image(systemName: "desktopcomputer")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                }

                Text("¡Te damos la bienvenida de nuevo!")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Cliente nativo Discord PC v8.0 — 0% WebView, 100% Rust + SwiftUI")
                    .font(.system(size: 13))
                    .foregroundColor(discordMuted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            // Tab Switcher
            HStack(spacing: 6) {
                ForEach(LoginTab.allCases) { tab in
                    let isSelected = selectedTab == tab
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab == .credentials ? "envelope.fill" : "key.fill")
                                .font(.system(size: 11, weight: .semibold))
                            Text(tab.title)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(isSelected ? .white : discordMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? discordBlurple : discordInputBG)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(discordInputBG.opacity(0.8))
            )

            // Active Form
            if selectedTab == .credentials {
                if store.mfaTicket != nil {
                    mfaFormSection
                } else {
                    credentialsFormSection
                }
            } else {
                tokenFormSection
            }

            // Error Banner
            if let error = store.authError, !error.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(discordRed)
                        .padding(.top, 1)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(error)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.95))
                            .fixedSize(horizontal: false, vertical: true)

                        if selectedTab == .credentials {
                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                selectedTab = .token
                            } label: {
                                Text("¿Discord pidió captcha? Usa inicio directo con Token →")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(discordBlurple)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(discordRed.opacity(0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(discordRed.opacity(0.45), lineWidth: 1)
                        )
                )
            }

            // Connection State indicator while connecting
            if store.isLoggingIn {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(discordBlurple)
                        .scaleEffect(0.85)
                    Text("Conectando vía motor nativo Rust (TLS rustls + Gateway v9)...")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(discordMuted)
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(26)
        .frame(maxWidth: 490)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(discordCardBG)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.55), radius: 28, x: 0, y: 14)
    }

    // MARK: - Credentials Form

    private var credentialsFormSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 3) {
                    Text("CORREO ELECTRÓNICO O TELÉFONO")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(Color.white.opacity(0.75))
                    Text("*")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(discordRed)
                }

                TextField("usuario@ejemplo.com", text: $email)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .keyboardType(.emailAddress)
                    .foregroundColor(.white)
                    .font(.system(size: 14))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(discordInputBG)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                            )
                    )
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 3) {
                    Text("CONTRASEÑA")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(Color.white.opacity(0.75))
                    Text("*")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(discordRed)
                }

                HStack(spacing: 8) {
                    Group {
                        if showPassword {
                            TextField("••••••••••••", text: $password)
                        } else {
                            SecureField("••••••••••••", text: $password)
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundColor(.white)
                    .font(.system(size: 14))

                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 13))
                            .foregroundColor(discordMuted)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(discordInputBG)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.white.opacity(0.07), lineWidth: 1)
                        )
                )
            }

            Button {
                submitCredentials()
            } label: {
                HStack(spacing: 8) {
                    if store.isLoggingIn {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    Text(store.isLoggingIn ? "Iniciando sesión..." : "Iniciar sesión")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(canSubmitCredentials ? discordBlurple : discordBlurple.opacity(0.45))
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSubmitCredentials || store.isLoggingIn)
            .padding(.top, 4)

            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11))
                    .foregroundColor(discordGreen)
                Text("Autenticación directa con Discord API v9 desde Rust. Sesión cifrada en iOS Keychain.")
                    .font(.system(size: 11))
                    .foregroundColor(discordMuted)
            }
        }
    }

    // MARK: - 2FA / MFA TOTP Form

    private var mfaFormSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 20))
                    .foregroundColor(discordBlurple)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Autenticación en dos pasos (2FA / MFA)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Text("Introduce el código TOTP de 6 dígitos de tu app autenticadora.")
                        .font(.system(size: 12))
                        .foregroundColor(discordMuted)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(discordBlurple.opacity(0.14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(discordBlurple.opacity(0.35), lineWidth: 1)
                    )
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("CÓDIGO DE AUTENTICACIÓN (6 DÍGITOS)")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(Color.white.opacity(0.75))

                TextField("000000", text: $mfaCode)
                    .keyboardType(.numberPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundColor(.white)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(discordInputBG)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(discordBlurple.opacity(0.45), lineWidth: 1)
                            )
                    )
            }

            HStack(spacing: 10) {
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    store.mfaTicket = nil
                    store.authError = nil
                    mfaCode = ""
                } label: {
                    Text("Volver")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(discordSurface)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    submitMFA()
                } label: {
                    HStack(spacing: 6) {
                        if store.isLoggingIn {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.8)
                        }
                        Text("Verificar 2FA")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(canSubmitMFA ? discordBlurple : discordBlurple.opacity(0.45))
                    )
                }
                .buttonStyle(.plain)
                .disabled(!canSubmitMFA || store.isLoggingIn)
            }
        }
    }

    // MARK: - Direct Token Form

    private var tokenFormSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("TOKEN DE DISCORD")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(Color.white.opacity(0.75))

                    Spacer()

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        if let clipboard = UIPasteboard.general.string {
                            tokenInput = clipboard
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.system(size: 10, weight: .semibold))
                            Text("Pegar")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(discordBlurple)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Group {
                        if showToken {
                            TextField("Pega tu token aquí...", text: $tokenInput)
                        } else {
                            SecureField("Pega tu token aquí...", text: $tokenInput)
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundColor(.white)
                    .font(.system(size: 13, design: .monospaced))

                    Button {
                        showToken.toggle()
                    } label: {
                        Image(systemName: showToken ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 13))
                            .foregroundColor(discordMuted)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(discordInputBG)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.white.opacity(0.07), lineWidth: 1)
                        )
                )
            }

            Toggle(isOn: $rememberInKeychain) {
                HStack(spacing: 6) {
                    Image(systemName: "key.icloud.fill")
                        .font(.system(size: 12))
                        .foregroundColor(discordGreen)
                    Text("Guardar sesión cifrada en iOS Keychain")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                }
            }
            .tint(discordBlurple)

            Button {
                submitToken()
            } label: {
                HStack(spacing: 8) {
                    if store.isLoggingIn {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    Text(store.isLoggingIn ? "Conectando al Gateway..." : "Conectar ahora con Token")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(canSubmitToken ? discordBlurple : discordBlurple.opacity(0.45))
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSubmitToken || store.isLoggingIn)

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 12))
                    .foregroundColor(discordBlurple)
                    .padding(.top, 1)
                Text("Ideal para conexión instantánea en 1 toque cuando Discord solicita verificación web captcha en inicio con correo. Tu token nunca sale del dispositivo salvo hacia discord.com vía TLS nativo.")
                    .font(.system(size: 11))
                    .foregroundColor(discordMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(discordInputBG.opacity(0.65))
            )
        }
    }

    // MARK: - Rust Engine Badge Footer

    private var engineBadgeFooter: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(discordGreen)
                .frame(width: 7, height: 7)

            Text("Rust 1.100 · Gateway v9 zlib-stream · Windows 11 Client")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.white.opacity(0.78))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(discordSurface.opacity(0.92))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    // MARK: - Actions & Validation

    private var canSubmitCredentials: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !password.isEmpty
    }

    private var canSubmitMFA: Bool {
        mfaCode.trimmingCharacters(in: .whitespacesAndNewlines).count >= 6
    }

    private var canSubmitToken: Bool {
        tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).count >= 20
    }

    private func submitCredentials() {
        guard canSubmitCredentials else { return }
        DiscordUtilsModule.shared.triggerLightHaptic()
        store.loginWithCredentials(
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
    }

    private func submitMFA() {
        let cleaned = mfaCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        DiscordUtilsModule.shared.triggerLightHaptic()
        store.submitMFACode(cleaned)
    }

    private func submitToken() {
        let cleaned = tokenInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        guard !cleaned.isEmpty else { return }
        DiscordUtilsModule.shared.triggerLightHaptic()
        store.loginWithToken(cleaned)
    }
}
