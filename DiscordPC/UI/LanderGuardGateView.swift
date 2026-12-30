import SwiftUI
import UIKit

struct LanderGuardRootView: View {
    @ObservedObject private var guardClient = LanderGuardClient.shared
    @State private var didStartBoot = false

    var body: some View {
        Group {
            if guardClient.isUnlocked {
                ContentView()
                    .id(guardClient.sessionGeneration)
            } else {
                LanderGuardGateView(guardClient: guardClient)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .all)
        .task {
            guard !didStartBoot else { return }
            didStartBoot = true
            await guardClient.bootVerify()
        }
    }
}

struct LanderGuardGateView: View {
    @ObservedObject var guardClient: LanderGuardClient
    @State private var keyInput: String = ""
    @State private var copiedHwid: Bool = false

    private let bgDark = Color(red: 11 / 255, green: 17 / 255, blue: 32 / 255)
    private let cardBG = Color(red: 17 / 255, green: 24 / 255, blue: 39 / 255)
    private let accentIndigo = Color(red: 99 / 255, green: 102 / 255, blue: 241 / 255)

    var body: some View {
        ZStack {
            bgDark.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 36)

                    // Brand Header
                    VStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(accentIndigo.opacity(0.16))
                                .frame(width: 68, height: 68)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(accentIndigo.opacity(0.45), lineWidth: 1)
                                )
                            Image(systemName: headerIconName)
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(headerIconColor)
                        }

                        Text("Discord PC by lander")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(.white)

                        Text("Lander Guard · Protección Ed25519 + AES-256")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }

                    // Dynamic Gate Card
                    VStack(alignment: .leading, spacing: 18) {
                        switch guardClient.state {
                        case .bootChecking, .verifying:
                            HStack(spacing: 12) {
                                ProgressView()
                                    .tint(.white)
                                Text(
                                    guardClient.state == .bootChecking
                                        ? "Verificando licencia y firmas..."
                                        : "Validando Key y descifrando Hook..."
                                )
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)

                        case .lockedByOwner(let message):
                            VStack(alignment: .leading, spacing: 12) {
                                Label("Acceso cerrado por el propietario", systemImage: "lock.shield.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255))

                                Text(message)
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)

                                Button {
                                    Task { await guardClient.bootVerify() }
                                } label: {
                                    Label("Volver a verificar", systemImage: "arrow.clockwise")
                                        .font(.system(size: 15, weight: .semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(accentIndigo)
                                        .foregroundColor(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .padding(.top, 6)
                            }

                        case .securityBlocked(let reason):
                            VStack(alignment: .leading, spacing: 12) {
                                Label("Seguridad de entorno bloqueada", systemImage: "exclamationmark.shield.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(Color(red: 251 / 255, green: 191 / 255, blue: 36 / 255))

                                Text(reason)
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)

                                Button {
                                    Task { await guardClient.bootVerify() }
                                } label: {
                                    Text("Reintentar")
                                        .font(.system(size: 15, weight: .semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(Color.white.opacity(0.12))
                                        .foregroundColor(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                            }

                        case .needsKey, .unlocked:
                            VStack(alignment: .leading, spacing: 14) {
                                Text("Activación requerida")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(.white)

                                Text("Ingresa tu Key personal para desbloquear la app en este iPhone. Cada Key queda vinculada a un solo dispositivo.")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.68))

                                HStack(spacing: 8) {
                                    TextField("LANDER-XXXX-XXXX-XXXX", text: $keyInput)
                                        .textInputAutocapitalization(.characters)
                                        .autocorrectionDisabled(true)
                                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 13)
                                        .background(bgDark)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                                        )

                                    Button {
                                        if let clip = UIPasteboard.general.string {
                                            keyInput = LanderGuardClient.normalizeKey(clip)
                                        }
                                    } label: {
                                        Image(systemName: "doc.on.clipboard")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.85))
                                            .frame(width: 46, height: 46)
                                            .background(Color.white.opacity(0.08))
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .accessibilityLabel("Pegar Key")
                                }

                                if let err = guardClient.errorMessage, !err.isEmpty {
                                    Text(err)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255))
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Button {
                                    Task { await guardClient.activate(rawKey: keyInput) }
                                } label: {
                                    Label("Activar licencia", systemImage: "key.fill")
                                        .font(.system(size: 15, weight: .semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(accentIndigo)
                                        .foregroundColor(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .disabled(keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                    }
                    .padding(22)
                    .background(cardBG)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )

                    // Device HWID Footer
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ID de este iPhone (HWID)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white.opacity(0.45))
                            Text("\(guardClient.deviceModelIdentifier) · \(guardClient.shortHWID)…")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(.white.opacity(0.75))
                        }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = guardClient.deviceHWID
                            copiedHwid = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                                copiedHwid = false
                            }
                        } label: {
                            Text(copiedHwid ? "Copiado" : "Copiar HWID")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(accentIndigo)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(accentIndigo.opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 6)

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: 460)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if keyInput.isEmpty {
                keyInput = guardClient.savedLicenseKey
            }
        }
    }

    private var headerIconName: String {
        switch guardClient.state {
        case .lockedByOwner: return "lock.fill"
        case .securityBlocked: return "exclamationmark.triangle.fill"
        default: return "checkmark.shield.fill"
        }
    }

    private var headerIconColor: Color {
        switch guardClient.state {
        case .lockedByOwner: return Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255)
        case .securityBlocked: return Color(red: 251 / 255, green: 191 / 255, blue: 36 / 255)
        default: return accentIndigo
        }
    }
}
