use crate::frb_generated::StreamSink;
use flutter_rust_bridge::for_generated::SseCodec;
use flutter_rust_bridge::frb;
use interprocess::local_socket::prelude::*;
use interprocess::local_socket::{GenericFilePath, ListenerOptions};
use std::io::{self, Read, Write};
use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, Sender};
use std::sync::{Arc, Mutex};
use std::thread;

static RUNNING: AtomicBool = AtomicBool::new(false);
static TO_IO_TX: Mutex<Option<Sender<Vec<u8>>>> = Mutex::new(None);
static CONNECTED: AtomicBool = AtomicBool::new(false);
static LAST_ERROR: Mutex<Option<String>> = Mutex::new(None);

// ── Wire format ──────────────────────────────────────────────────────────────
//
// Each sink message is a discrete event framed by flutter_rust_bridge's SSE codec.
// Within each message: [1 byte type][payload bytes]
//
// Types:
//   0x00  Ready        – server listening, no payload
//   0x01  Connected    – client accepted, no payload
//   0x02  Disconnected – client gone, no payload
//   0x03  Data         – raw data from Go core
//   0x04  Error        – UTF-8 error string

const TYPE_READY: u8 = 0x00;
const TYPE_CONNECTED: u8 = 0x01;
const TYPE_DISCONNECTED: u8 = 0x02;
const TYPE_DATA: u8 = 0x03;
const TYPE_ERROR: u8 = 0x04;

fn make_frame(ty: u8, payload: &[u8]) -> Vec<u8> {
    let mut v = Vec::with_capacity(1 + payload.len());
    v.push(ty);
    v.extend_from_slice(payload);
    v
}

/// Delete the Unix domain socket file. No-op on Windows (named pipes).
fn cleanup_socket(path: &str) {
    #[cfg(unix)]
    {
        if Path::new(path).exists() {
            let _ = std::fs::remove_file(path);
        }
    }
    #[cfg(windows)]
    {
        let _ = path;
    }
}

/// Start an IPC server. On Windows uses `\\.\pipe\<name>`, on Unix a local socket file.
/// The server survives client disconnect and accepts new connections.
/// Received messages are pushed to `sink`, exposed as `Stream<Uint8List>` on the Dart side.
/// Call `stop_ipc_server` to tear down.
#[frb]
pub fn start_ipc_server(name: String, sink: StreamSink<Vec<u8>, SseCodec>) -> Result<(), String> {
    if RUNNING.swap(true, Ordering::SeqCst) {
        // Flutter hot restart reloads Dart but Rust statics persist.
        // Clean up the previous run so we can start fresh.
        RUNNING.store(false, Ordering::SeqCst);
        CONNECTED.store(false, Ordering::SeqCst);
        if let Ok(mut guard) = TO_IO_TX.lock() {
            *guard = None;
        }
        // Give the old io thread a moment to see RUNNING=false and exit
        std::thread::sleep(std::time::Duration::from_millis(50));
        // Clean up stale socket file from the old run
        cleanup_socket(&name);
        // swap set RUNNING to true above; we stored false for cleanup, restore it
        RUNNING.store(true, Ordering::SeqCst);
    }

    // Clean up stale socket file from previous crash
    cleanup_socket(&name);

    thread::Builder::new()
        .name("ipc-server".into())
        .spawn(move || io_loop(name, sink))
        .map_err(|e| format!("Failed to spawn thread: {e}"))?;

    Ok(())
}

/// Stop the running IPC server and free all resources.
#[frb]
pub fn stop_ipc_server() -> Result<(), String> {
    if !RUNNING.swap(false, Ordering::SeqCst) {
        return Err("IPC server is not running".into());
    }
    CONNECTED.store(false, Ordering::SeqCst);
    // Drop sender to unblock writer thread (no-op if in accept state)
    if let Ok(mut guard) = TO_IO_TX.lock() {
        *guard = None;
    }
    Ok(())
}

/// Returns true when a client is connected to the IPC server.
#[frb]
pub fn is_ipc_connected() -> bool {
    CONNECTED.load(Ordering::SeqCst)
}

/// Send a message to the connected client.
/// Returns an error if no client is connected, or if a previous async write failed.
#[frb]
pub fn send_ipc_message(data: Vec<u8>) -> Result<(), String> {
    if !CONNECTED.load(Ordering::SeqCst) {
        return Err("IPC client is not connected".into());
    }
    if let Ok(mut guard) = LAST_ERROR.lock() {
        if let Some(err) = guard.take() {
            return Err(err);
        }
    }
    let guard = TO_IO_TX
        .lock()
        .map_err(|e| format!("Lock poisoned: {e}"))?;
    let tx = guard.as_ref().ok_or("IPC server is not running")?;
    tx.send(data)
        .map_err(|e| format!("Failed to send: {e}"))
}

// ── I/O helpers ─────────────────────────────────────────────────────────────

fn write_frame(mut writer: impl Write, data: &[u8]) -> io::Result<()> {
    let len = data.len() as u32;
    writer.write_all(&len.to_le_bytes())?;
    writer.write_all(data)?;
    writer.flush()
}

fn read_frame(mut reader: impl Read) -> io::Result<Vec<u8>> {
    let mut len_buf = [0u8; 4];
    reader.read_exact(&mut len_buf)?;
    let len = u32::from_le_bytes(len_buf) as usize;
    let mut payload = vec![0u8; len];
    reader.read_exact(&mut payload)?;
    Ok(payload)
}

// ── I/O thread ──────────────────────────────────────────────────────────────

fn io_loop(name: String, sink: StreamSink<Vec<u8>, SseCodec>) {
    let fs_name = match name.clone().to_fs_name::<GenericFilePath>() {
        Ok(n) => n,
        Err(e) => {
            let _ = sink.add(make_frame(TYPE_ERROR, format!("name error: {e}").as_bytes()));
            RUNNING.store(false, Ordering::SeqCst);
            return;
        }
    };

    let listener = match ListenerOptions::new().name(fs_name).create_sync() {
        Ok(l) => l,
        Err(e) => {
            let _ = sink.add(make_frame(TYPE_ERROR, format!("bind error: {e}").as_bytes()));
            RUNNING.store(false, Ordering::SeqCst);
            return;
        }
    };

    let _ = sink.add(make_frame(TYPE_READY, &[]));

    // ── Accept loop ───────────────────────────────────────────────────────
    while RUNNING.load(Ordering::SeqCst) {
        let stream = match listener.accept() {
            Ok(s) => s,
            Err(e) => {
                if RUNNING.load(Ordering::SeqCst) {
                    let _ = sink.add(
                        make_frame(TYPE_ERROR, format!("accept error: {e}").as_bytes()),
                    );
                }
                break;
            }
        };

        // Create a fresh mpsc channel for this connection
        let (tx, rx) = mpsc::channel::<Vec<u8>>();
        if let Ok(mut guard) = TO_IO_TX.lock() {
            *guard = Some(tx);
        }

        CONNECTED.store(true, Ordering::SeqCst);
        if sink.add(make_frame(TYPE_CONNECTED, &[])).is_err() {
            CONNECTED.store(false, Ordering::SeqCst);
            break;
        }

        let (recv_half, send_half) = stream.split();
        let running = Arc::new(AtomicBool::new(true));
        let wr = Arc::clone(&running);

        let (err_tx, err_rx) = mpsc::channel::<String>();

        // Writer thread
        let writer = thread::spawn(move || {
            let mut sender = send_half;
            while wr.load(Ordering::SeqCst) {
                match rx.recv() {
                    Ok(data) => {
                        if let Err(e) = write_frame(&mut sender, &data) {
                            let _ = err_tx.send(format!("write error: {e}"));
                            break;
                        }
                    }
                    Err(mpsc::RecvError) => break,
                }
            }
            wr.store(false, Ordering::SeqCst);
        });

        // Reader loop
        let mut receiver = recv_half;
        loop {
            match read_frame(&mut receiver) {
                Ok(data) => {
                    if sink.add(make_frame(TYPE_DATA, &data)).is_err() {
                        break;
                    }
                }
                Err(e) => {
                    let _ = sink.add(
                        make_frame(TYPE_ERROR, format!("read error: {e}").as_bytes()),
                    );
                    break;
                }
            }
        }

        running.store(false, Ordering::SeqCst);
        // Drop sender so rx.recv() in writer thread unblocks with RecvError
        if let Ok(mut guard) = TO_IO_TX.lock() {
            *guard = None;
        }
        writer.join().ok();

        if let Ok(msg) = err_rx.try_recv() {
            if let Ok(mut guard) = LAST_ERROR.lock() {
                *guard = Some(msg.clone());
            }
            let _ = sink.add(make_frame(TYPE_ERROR, msg.as_bytes()));
        }

        CONNECTED.store(false, Ordering::SeqCst);
        if sink.add(make_frame(TYPE_DISCONNECTED, &[])).is_err() {
            break;
        }
    }

    // ── Teardown ──────────────────────────────────────────────────────────
    RUNNING.store(false, Ordering::SeqCst);
    if let Ok(mut guard) = TO_IO_TX.lock() {
        *guard = None;
    }
    cleanup_socket(&name);
}
