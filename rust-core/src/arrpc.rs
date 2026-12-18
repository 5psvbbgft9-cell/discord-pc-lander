use base64::engine::general_purpose::STANDARD;
use base64::Engine;
use serde::Serialize;
use sha1::{Digest, Sha1};
use std::io::{Read, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicBool, AtomicU16, AtomicU64, AtomicUsize, Ordering};
use std::thread;
use std::time::Duration;

const WS_GUID: &str = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const MAX_ACTIVE_CLIENTS: usize = 16;

static ARRPC_RUNNING: AtomicBool = AtomicBool::new(false);
static ARRPC_PORT: AtomicU16 = AtomicU16::new(0);
static ARRPC_CONNECTIONS: AtomicU64 = AtomicU64::new(0);
static ARRPC_ACTIVE_CLIENTS: AtomicUsize = AtomicUsize::new(0);

struct ActiveClientGuard;

impl Drop for ActiveClientGuard {
    fn drop(&mut self) {
        ARRPC_ACTIVE_CLIENTS.fetch_sub(1, Ordering::AcqRel);
    }
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ArRpcStatus {
    pub running: bool,
    pub port: u16,
    pub total_connections: u64,
    pub endpoint: String,
}

/// Starts a lightweight native Rust arRPC WebSocket bridge on 127.0.0.1:6463..6472
/// matching OpenAsar/arRPC and Equibop's local Rich Presence bridge.
pub fn start_server() -> u16 {
    if ARRPC_RUNNING.load(Ordering::Relaxed) {
        return ARRPC_PORT.load(Ordering::Relaxed);
    }

    let mut bound: Option<(TcpListener, u16)> = None;
    for port in 6463u16..=6472u16 {
        if let Ok(listener) = TcpListener::bind(("127.0.0.1", port)) {
            bound = Some((listener, port));
            break;
        }
    }

    let Some((listener, port)) = bound else {
        return 0;
    };

    ARRPC_PORT.store(port, Ordering::Relaxed);
    ARRPC_RUNNING.store(true, Ordering::Relaxed);

    thread::spawn(move || {
        for incoming in listener.incoming() {
            match incoming {
                Ok(stream) => {
                    let prev = ARRPC_ACTIVE_CLIENTS.fetch_add(1, Ordering::AcqRel);
                    if prev >= MAX_ACTIVE_CLIENTS {
                        ARRPC_ACTIVE_CLIENTS.fetch_sub(1, Ordering::AcqRel);
                        drop(stream);
                        continue;
                    }
                    ARRPC_CONNECTIONS.fetch_add(1, Ordering::Relaxed);
                    thread::spawn(move || {
                        let _guard = ActiveClientGuard;
                        handle_client(stream);
                    });
                }
                Err(_) => {
                    thread::sleep(Duration::from_millis(50));
                }
            }
        }
        ARRPC_RUNNING.store(false, Ordering::Relaxed);
    });

    port
}

pub fn status() -> ArRpcStatus {
    let running = ARRPC_RUNNING.load(Ordering::Relaxed);
    let port = ARRPC_PORT.load(Ordering::Relaxed);
    let endpoint = if running && port > 0 {
        format!("ws://127.0.0.1:{}", port)
    } else {
        "stopped".to_string()
    };
    ArRpcStatus {
        running,
        port,
        total_connections: ARRPC_CONNECTIONS.load(Ordering::Relaxed),
        endpoint,
    }
}

fn handle_client(mut stream: TcpStream) {
    let _ = stream.set_read_timeout(Some(Duration::from_secs(10)));
    let _ = stream.set_write_timeout(Some(Duration::from_secs(5)));

    let mut buf = [0u8; 4096];
    let n = match stream.read(&mut buf) {
        Ok(n) if n > 0 => n,
        _ => return,
    };

    let req = String::from_utf8_lossy(&buf[..n]);
    let mut ws_key: Option<String> = None;
    for line in req.lines() {
        let lower = line.to_ascii_lowercase();
        if let Some(rest) = lower.strip_prefix("sec-websocket-key:") {
            let offset = line.len() - rest.len();
            ws_key = Some(line[offset..].trim().to_string());
            break;
        }
    }

    if let Some(key) = ws_key {
        let mut hasher = Sha1::new();
        hasher.update(key.as_bytes());
        hasher.update(WS_GUID.as_bytes());
        let accept = STANDARD.encode(hasher.finalize());

        let handshake = format!(
            "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {}\r\n\r\n",
            accept
        );
        if stream.write_all(handshake.as_bytes()).is_err() {
            return;
        }

        let ready_payload = r#"{"cmd":"DISPATCH","data":{"v":1,"config":{"cdn_host":"cdn.discordapp.com","api_endpoint":"//discord.com/api","environment":"production"}},"evt":"READY","nonce":null}"#;
        let _ = write_ws_text_frame(&mut stream, ready_payload);

        // Handle local RPC probes cleanly (Close 0x08 and Ping 0x09 -> Pong 0x0A).
        let mut scratch = [0u8; 1024];
        for _ in 0..8 {
            match stream.read(&mut scratch) {
                Ok(0) | Err(_) => break,
                Ok(bytes_read) => {
                    let opcode = scratch[0] & 0x0F;
                    if opcode == 0x08 {
                        let _ = stream.write_all(&[0x88, 0x00]);
                        break;
                    } else if opcode == 0x09 && bytes_read >= 2 {
                        let _ = stream.write_all(&[0x8A, 0x00]);
                    }
                }
            }
        }
    } else {
        let body = r#"{"service":"discord_pc_arrpc","version":"10.3.0","runtime":"rust-arm64"}"#;
        let response = format!(
            "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            body.len(),
            body
        );
        let _ = stream.write_all(response.as_bytes());
    }
}

fn write_ws_text_frame(stream: &mut TcpStream, text: &str) -> std::io::Result<()> {
    let payload = text.as_bytes();
    let mut frame = Vec::with_capacity(payload.len() + 10);
    frame.push(0x81); // FIN + text opcode
    if payload.len() < 126 {
        frame.push(payload.len() as u8);
    } else if payload.len() <= u16::MAX as usize {
        frame.push(126);
        frame.extend_from_slice(&(payload.len() as u16).to_be_bytes());
    } else {
        frame.push(127);
        frame.extend_from_slice(&(payload.len() as u64).to_be_bytes());
    }
    frame.extend_from_slice(payload);
    stream.write_all(&frame)
}
