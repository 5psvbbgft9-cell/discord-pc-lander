# Discord PC by lander — v10.2 (Equibop iOS Port)

Cliente nativo de **Discord PC Original (Windows Desktop)** para iPhone (`com.lander.discordpc`), basado en la arquitectura open-source de **Equibop / Equicord**:

- **100% Discord PC Original** (Stable / PTB / Canary) sin interfaces clonadas ni barras de navegador.
- **Equicord + Equibop oficial embebido offline** (380+ plugins, inyección `atDocumentStart` sin bloqueos CSP).
- **Puentes IPC de escritorio reales**: `window.DiscordNative`, `window.VesktopNative` y `window.EquibopNative`.
- **WebRTC.xcframework M159 ARM64** + audio de voz/videollamadas y segundo plano.
- **Núcleo compilado en Rust ARM64 (`libdiscord_core_rs.a`)**: servidor local `arRPC` (`127.0.0.1:6463`), Krisp DSP, Zlib Gateway y verificación SHA-256.
- **Zoom Libre 1%–500% desbloqueable** con botón flotante movible, barra rápida inline y centro de control (toque 3 dedos / doble toque 2 dedos / agitar).

## Novedades v10.2
- **Fix definitivo Micrófono Error 3002 (con y sin Bluetooth):** Eliminado el espía global de `GainNode(0)` que confundía la puerta interna de silencio/VAD de Discord con volumen 0% y bloqueaba el audio del micrófono en silencio permanente. En modo sin Bluetooth, `AVAudioSession` ahora usa `.default` sin reiniciar la ruta de voz ni pelear con `WKWebView`.
- **Fix definitivo Zoom de lados e iconos de servidores:** Corrección de WebKit Bug 23113 para `<svg><foreignObject>` bajo CSS `zoom` (los iconos de servidores y avatares con máscara ya no se agrandan ni se cortan a los lados) y respeto real a los márgenes seguros horizontales del iPhone (con interruptor en el Centro de control).
- **Barra de Zoom 60 FPS instantánea (sin congelamiento):** Arrastrar el deslizador de zoom ahora previsualiza por GPU a 60 FPS sin reflows del DOM y aplica un único reajuste nítido al soltar el dedo.

## Novedades v10.1

- **Micrófono nativo 100% funcional con Bluetooth A2DP Hi-Fi**: corregido el bucle de renderizado de `ScriptProcessorNode` en WebKit iOS (conectado a `destination` en silencio), formato de captura nativo `inputFormat` en `AVAudioEngine`, dispositivo `"Micrófono (Yeti X)"` siempre visible en `enumerateDevices()` y fallback automático.
- **Cero reinicios en canales con mucha gente**: eliminada la creación masiva de `<audio>` y `AnalyserNode` por cada participante en `onIncomingTrack`, desactivado `__yexConfiMod` (que acumulaba 2 MB por paquete de Gateway) y añadido `content-visibility: auto` en listas de miembros + piso nativo `0.58` para reducir VRAM GPU.
- **Un solo Hook (solo Modo Stream)**: eliminado por completo el Hook duplicado no-stealth y sus funciones de plataforma/estado inyectadas dentro de Discord.
- **Teclado libre al transmitir (Go Live)**: puedes abrir el teclado y escribir normalmente mientras transmites sin que el teclado salga jamás en tu transmisión.
- **Estéreo real y paneo perfecto de las demás personas**: SDP `stereo=1;sprop-stereo=1;maxplaybackrate=48000;cbr=1` siempre activo en recepción y transmisión + salida A2DP Estéreo sin downmix mono.

## Novedades v9.9

- **Cero Hook duplicado (Modo Solo Motor en Discord)**: con Modo Stream activo, el Hook dentro de Discord corre solo como motor de audio (`0` HTML, `0` CSS, `0` botones en el DOM de Discord), eliminando por completo la duplicación y ahorrando RAM/CPU.
- **Zoom estable sin letras gigantes y bloqueo total del auto-zoom al tocar**: eliminado CSS `zoom` (sustituido por escala GPU + `-webkit-text-size-adjust: 100%`), bloqueado `viewForZooming -> nil`, `pinchGestureRecognizer` desactivado, viewport `user-scalable=no` y `font-size >= 16px` en inputs.
- **Sin pantalla gris congelada**: recuperación automática con splash original de Discord (Clyde) y reconstrucción limpia de `WKWebView` si iOS cierra `WebContent`.
- **Volumen de entrada de Discord 100% funcional (0% = silencio real)**: `C.processedStream` y clones de pista preservan la marca local para el espía de `GainNode` + sincronización en vivo con `MediaEngineStore` y el deslizador DOM.
- **Audífonos Bluetooth A2DP Estéreo Hi-Fi + Micrófono del iPhone (puente nativo `AVAudioEngine`)**: captura el micrófono del iPhone nativamente en Swift con `AVAudioEngine` (sin abrir `getUserMedia` de audio en el `GPUProcess` de WebKit), manteniendo tus audífonos Bluetooth en A2DP Estéreo 48 kHz sin bajar jamás a calidad HFP mono.

## Novedades v9.8

- **Anti-Jetsam profundo (-65% VRAM GPU, cero reinicios en Go Live y chat pesado)**: escala nativa de `WKWebView` elevada a mínimo `0.68` (mismo Zoom 1%–500% mediante CSS Zoom), captura Go Live optimizada con `callAsyncJavaScript` (sin fugas de AST en JSC, sin bitmaps duplicados, `— □ ×` dibujado en canvas), desactivación de `backdrop-filter` pesados y recuperación silenciosa sin interrumpir con splash.
- **Pantalla de inicio original de Discord PC**: splash oscuro minimalista (`#1e1f22`) con el logotipo clásico de Clyde animado, fiel al cliente de escritorio.
- **Tu Hook original `by lander` en Modo Stream (sin clones)**: ejecuta tu interfaz HTML/CSS original (`#yex-root`) dentro de `SecureStealthOverlay` (capa segura de hardware) — 100% invisible en capturas, grabaciones, AirPlay y Go Live, visible e interactiva solo para ti con paso transparente de toques hacia Discord.
- **Barra "Volumen de entrada" corregida (0% = silencio real)**: corregido el cableado en paralelo de `rewireOut()` en `lander_hook.js` a estrictamente en serie (`postAtten -> discordInputVolGain -> dest`) + espía directo del `GainNode` de micrófono local de Discord y seguimiento reactivo del deslizador DOM.
- **Audio Bluetooth Hi-Fi (A2DP Stereo) + Micrófono del iPhone**: pre-bloqueo `callStarting` antes de abrir CoreAudio, sesión `.default` + `.allowBluetoothA2DP` (sin degradación HFP mono), recuperación forzada anti-HFP, inyección de `deviceId` exacto del micrófono del iPhone y selector nativo `AVRoutePickerView` en el Centro de Control.

## Novedades v9.7
- **Optimización Anti-Jetsam (RAM) sin quitar funciones**: liberación inmediata de caché de scripts al cargar WebKit, hit-testing sin `CALayer.render(in:)` en capas invisibles, `autoreleasepool` en capturas Go Live, caché Rust limitada a 2 MB, descompresión Zlib limitada a 8 MB y limpieza automática en `didReceiveMemoryWarning`.
- **Volumen de Entrada PC funcional en tiempo real**: el control deslizante nativo de Discord ("Volumen de entrada") ajusta realmente la ganancia saliente (`0%` a `200%`) tanto con el Hook activo como con Voice Modules x10b.
- **Barra de ventana PC (`— □ ×`) limpia y visible en Go Live**: barra superior oscura estilo Windows 11 sin texto "Discord", alineada de borde a borde en horizontal y vertical, visible en capturas, grabaciones y transmisiones Go Live.
- **Voice Modules x10b real (independiente del Hook)**: aplica Opus 510 kbps CBR Stereo + DTX OFF + bypass AEC/NS/AGC a nivel de transporte WebRTC sin auto-activar los botones `x10` del Hook `by lander` (que inician en `OFF`).
- **Hook `by lander` en Modo Stream (100% invisible)**: panel nativo SwiftUI montado dentro de `SecureStealthOverlay` (capa segura de hardware) con las 7 pestañas completas — invisible en capturas, grabaciones, AirPlay y Go Live, visible e interactivo solo para ti.
- **Audio Bluetooth Hi-Fi (A2DP Stereo) + Micrófono del iPhone**: enrutamiento `AVAudioSession` que mantiene tus audífonos Bluetooth en estéreo 48 kHz A2DP mientras hablas por el micrófono del iPhone, protegido contra reinicios de WebKit/WebRTC.

## Descarga directa (.ipa)
Instala la última compilación desde **Releases → `DiscordPC-Lander.ipa`** usando AltStore, SideStore, Sideloadly o TrollStore.
