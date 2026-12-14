# Discord PC (v8.0 — Cliente 100% Nativo Rust + WebRTC + SwiftUI)

Cliente **100% nativo de Discord PC Desktop (Windows)** para iPhone (**iOS 17.0+**, 60–120 FPS ProMotion) construido con **0% WebView / 0% Safari** (`WebKit` y `SafariServices` eliminados por completo). Combina un **motor núcleo compilado en Rust (`libdiscord_pc_core.a` para `aarch64-apple-ios`)**, el motor multimedia nativo **`WebRTC.xcframework` (M159 ARM64)** embebido dentro del `.ipa` y una interfaz **SwiftUI de escritorio Windows de 4 columnas** con **Zoom Libre de `1%` a `500%`** y controles siempre accesibles.

---

## Arquitectura Nativa v8.0 (0% WebView)

- **Motor Rust Core (`RustCore/` → `libdiscord_pc_core.a`)**:
  - Runtime asíncrono **`tokio`** + TLS puro en Rust (**`rustls`** + **`webpki-roots`**, sin dependencias de OpenSSL).
  - Cliente de **Discord Gateway v9** con compresión **`zlib-stream`** (`flate2`), latido (*heartbeat*) automático, reconexión y presencia en vivo.
  - Cliente **REST API v9** con cabecera `X-Super-Properties` de escritorio Windows (`Discord Client`), autenticación por credenciales + MFA TOTP o Token guardado en **iOS Keychain**.
  - Procesamiento **Audio DSP** en Rust (`dpc_process_audio_rms_db`) para medición RMS en dB, ganancia y puerta de ruido Krisp en tiempo real.
  - Puente C FFI limpio en [`DiscordPC/Bridge/discord_pc_core.h`](DiscordPC/Bridge/discord_pc_core.h) con despacho de eventos JSON hacia SwiftUI.
- **Motor Multimedia Nativo (`WebRTC.xcframework` M159 ARM64)**:
  - Empaquetado directamente como framework dinámico nativo en `DiscordPC.app/Frameworks/WebRTC.framework` (códecs VP9, H.264, AV1, Opus, transporte DTLS/SRTP e ICE).
  - Integrado con `AVFoundation`, `AudioToolbox`, `CoreMedia`, `VideoToolbox` y soporte de audio/VoIP en segundo plano (`UIBackgroundModes: audio, voip`).
- **Interfaz SwiftUI Windows Desktop de 4 Columnas**:
  - Columna de servidores, barra lateral de canales/DMs con panel de usuario y voz, vista de chat nativa (mensajes, respuestas, reacciones, adjuntos y *embeds*) y lista de miembros en tiempo real.
- **Zoom Libre `1%–500%` + Lienzo 2D**:
  - Control total desde **`1%` hasta `500%`** mediante deslizador continuo, botones `-` / `+`, accesos rápidos (`25%`, `50%`, `75%`, `100%`, `150%`, `250%`, `500%`) y gesto de pellizco con dos dedos (`MagnifyGesture`).
  - Desplazamiento fluido en 2D (horizontal y vertical) cuando el zoom supera el `100%`.
- **Zoom y Controles Siempre Accesibles (HUD Independiente)**:
  - La barra de título superior estilo Windows (`zIndex(100)`) y la píldora flotante de **Zoom & Controles** (`zIndex(200)`) se renderizan estrictamente **fuera del lienzo escalado** en SwiftUI nativo, garantizando acceso instantáneo en cualquier nivel de zoom sin quedar nunca bloqueados.

---

## Los 10 Módulos Nativos de iOS (v8.0)

Cada módulo del cliente de escritorio cuenta con su implementación nativa registrada en [`DiscordModuleRegistry`](DiscordPC/Core/DiscordModuleRegistry.swift) e inspeccionable desde el **Inspector de Módulos Nativos**:

| # | Módulo | Motor / Framework Nativo | Funcionalidad en iOS |
|---|---|---|---|
| 1 | **`discord_rust_core`** | Rust (`tokio` + `rustls` + `flate2`) + `Security` | Motor Gateway v9 (`zlib-stream`), API REST v9, identidad Windows Desktop, Keychain y `settings.json` atómico. |
| 2 | **`discord_webrtc_native`** | `WebRTC.xcframework` (M159 ARM64) + `AVAudioEngine` | Motor nativo de voz/video, sesión `AVAudioSession` (`voiceChat`/`measurement`), enrutamiento altavoz/Bluetooth y SFX PCM. |
| 3 | **`discord_krisp`** | Rust DSP + `AVFoundation` (Voice Isolation) | Aislamiento de voz por hardware en iOS 17+ y puerta de ruido DSP configurable en dB calculada en Rust. |
| 4 | **`discord_clips`** | `ReplayKit` (`RPScreenRecorder`) | Grabación nativa de pantalla y micrófono dentro de la app con vista previa (`RPPreviewViewController`) y guardado en Fotos. |
| 5 | **`discord_media`** | `URLSession` + `Photos` + `UIKit` | Descarga directa de adjuntos, portapapeles (`UIPasteboard`), guardado en galería (`PHPhotoLibrary`) y hoja de compartir. |
| 6 | **`discord_asset_cache`** | `URLCache` + `FileManager` | Caché nativa en memoria y disco para avatares, íconos de servidores y adjuntos multimedia (sin WebKit). |
| 7 | **`discord_utils`** | `Mach` + `ProcessInfo` + `UserNotifications` | Telemetría real de RAM/CPU/térmica/batería, notificaciones locales, *badge* en ícono y respuesta háptica. |
| 8 | **`discord_spellcheck`** | `UIKit` (`UITextChecker`) | Corrector ortográfico nativo multi-idioma y diccionario de palabras aprendidas en el compositor de chat. |
| 9 | **`discord_rpc`** | Rust Gateway (`op: 3`) | Presencia enriquecida (*Rich Presence*) personalizable enviada directamente desde el motor Rust al Gateway de Discord. |
| 10 | **`discord_overlay2`** | `SwiftUI` + `CADisplayLink` | HUD flotante ProMotion **60–120 FPS**, uso de RAM en vivo, estado de voz y controles rápidos independientes del zoom. |

---

## Estructura del Proyecto

```text
discord-pc-lander/
├── RustCore/
│   ├── Cargo.toml                     # Crate staticlib discord_pc_core (tokio, rustls, flate2)
│   └── src/                           # Gateway v9, REST v9, Audio DSP y exportaciones C FFI
├── Frameworks/                        # WebRTC.xcframework (descargado y verificado en CI)
├── DiscordPC/
│   ├── Bridge/
│   │   └── discord_pc_core.h          # Bridging header C FFI Rust <-> Swift
│   ├── Core/                          # Store reactivo, modelos Codable, preferencias 1%–500% y Keychain
│   ├── Modules/                       # 10 módulos nativos (Voz/WebRTC, Krisp, Clips, Media, Caché, RPC...)
│   ├── UI/                            # Escritorio 4 columnas, Login nativo, Zoom/Controles HUD e Inspector
│   ├── Assets.xcassets/
│   ├── DiscordPCApp.swift             # Punto de entrada SwiftUI v8.0 y ciclo de vida nativo
│   └── Info.plist                     # v8.0.0 (build 8), ProMotion 120Hz, audio/voip y esquema discord://
├── project.yml                        # Especificación XcodeGen (Rust staticlib + WebRTC.xcframework)
└── .github/workflows/build-ipa.yml    # Pipeline CI/CD en macos-15 con verificación 0% WebKit
```

---

## Instalación (`.ipa` sin Jailbreak)

1. Descarga el archivo `DiscordPC-Lander.ipa` más reciente desde **[Releases (`latest`)](https://github.com/5psvbbgft9-cell/discord-pc-lander/releases/tag/latest)**.
2. Instálalo en tu iPhone (**iOS 17.0 o superior**, chip `arm64`) usando **AltStore**, **SideStore**, **Sideloadly**, **Feather** o **TrollStore**.
3. Inicia sesión de forma nativa con tu correo/contraseña (+ código MFA TOTP si está activo) o con tu Token de Discord.
4. Ajusta el **Zoom (`1%–500%`)** y los controles en cualquier momento desde la barra superior o el botón flotante de **Zoom & Controles**.

---

## Compilación Automática (CI/CD)

Cada `push` o ejecución manual (`workflow_dispatch`) de [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) en **`macos-15`**:

1. Instala el objetivo de Rust **`aarch64-apple-ios`** y compila `RustCore/Cargo.toml` en modo `--release` (`IPHONEOS_DEPLOYMENT_TARGET=17.0`), verificando `libdiscord_pc_core.a`.
2. Descarga y valida por **SHA-256** el paquete oficial **`WebRTC-M159.xcframework.zip`** (`stasel/WebRTC` `159.0.0`), extrayendo `Frameworks/WebRTC.xcframework` con el binario nativo `ios-arm64`.
3. Genera `DiscordPC.xcodeproj` mediante **XcodeGen** usando [`project.yml`](project.yml) (v8.0.0 build 8, Swift 5.9, iOS 17.0, 0% WebKit).
4. Compila el archivo `.xcarchive` sin firma (`xcodebuild archive -sdk iphoneos`) y empaqueta `DiscordPC-Lander.ipa`.
5. Verifica que `Payload/DiscordPC.app/Frameworks/WebRTC.framework/WebRTC` esté embebido y confirma con `otool -L` **cero enlace con `WebKit` o `SafariServices`**.
6. Publica `DiscordPC-Lander.ipa` directamente en **GitHub Releases (`latest`)** y como **Workflow Artifact**.
