# Discord PC by lander — v9.0 (Equibop iOS Port)

Cliente nativo de **Discord PC Original (Windows Desktop)** para iPhone (`com.lander.discordpc`), basado en la arquitectura open-source de **Equibop / Equicord**:

- **100% Discord PC Original** (Stable / PTB / Canary) sin interfaces clonadas ni barras de navegador.
- **Equicord + Equibop oficial embebido offline** (380+ plugins, inyección `atDocumentStart` sin bloqueos CSP).
- **Puentes IPC de escritorio reales**: `window.DiscordNative`, `window.VesktopNative` y `window.EquibopNative`.
- **WebRTC.xcframework M159 ARM64** + audio de voz/videollamadas y segundo plano.
- **Núcleo compilado en Rust ARM64 (`libdiscord_core_rs.a`)**: servidor local `arRPC` (`127.0.0.1:6463`), Krisp DSP, Zlib Gateway y verificación SHA-256.
- **Zoom Libre 1%–500% desbloqueable** con botón flotante movible, barra rápida inline y centro de control (toque 3 dedos / doble toque 2 dedos / agitar).

## Descarga directa (.ipa)
Instala la última compilación desde **Releases → `DiscordPC-Lander.ipa`** usando AltStore, SideStore, Sideloadly o TrollStore.
