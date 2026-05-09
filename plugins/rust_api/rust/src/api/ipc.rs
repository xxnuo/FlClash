use crate::frb_generated::StreamSink;
use flutter_rust_bridge::for_generated::SseCodec;
use flutter_rust_bridge::frb;
use interprocess::local_socket::prelude::*;
use interprocess::local_socket::{GenericFilePath, ListenerNonblockingMode, ListenerOptions};
use std::io::{self, Read, Write};
use std::path::Path;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::mpsc::{self, Sender};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

static RUNNING: AtomicBool = AtomicBool::new(false);
static TO_IO_TX: Mutex<Option<Sender<Vec<u8>>>> = Mutex::new(None);
static CONNECTED: AtomicBool = AtomicBool::new(false);
static LAST_ERROR: Mutex<Option<String>> = Mutex::new(None);
static IO_HANDLE: Mutex<Option<thread::JoinHandle<()>>> = Mutex::new(None);
static GENERATION: AtomicU64 = AtomicU64::new(0);

// ── Wire format ──────────────────────────────────────────────────────────────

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

/// Stop the running server and start a new one.
///
/// The old io thread is signalled to stop and abandoned — it will terminate
/// on its own when the Go core disconnects. A generation counter prevents
/// the old thread from cleaning up the new server's resources on exit.
#[frb]
pub fn restart_ipc_server(
    name: String,
    sink: StreamSink<Vec<u8>, SseCodec>,
) -> Result<(), String> {
    // Bump generation first so the old thread, when it eventually exits,
    // will skip all global-state cleanup (RUNNING, TO_IO_TX, socket, IO_HANDLE).
    GENERATION.fetch_add(1, Ordering::SeqCst);

    // Signal old server to stop.
    RUNNING.store(false, Ordering::SeqCst);
    CONNECTED.store(false, Ordering::SeqCst);
    if let Ok(mut guard) = TO_IO_TX.lock() {
        *guard = None;
    }
    if let Ok(mut guard) = IO_HANDLE.lock() {
        *guard = None;
    }
    cleanup_socket(&name);

    // Start fresh.
    RUNNING.store(true, Ordering::SeqCst);

    let handle = thread::Builder::new()
        .name("ipc-server".into())
        .spawn(move || io_loop(name, sink))
        .map_err(|e| {
            RUNNING.store(false, Ordering::SeqCst);
            format!("Failed to spawn thread: {e}")
        })?;

    if let Ok(mut guard) = IO_HANDLE.lock() {
        *guard = Some(handle);
    }

    Ok(())
}

/// Stop the running IPC server and free all resources.
#[frb]
pub fn stop_ipc_server() -> Result<(), String> {
    if !RUNNING.load(Ordering::SeqCst) {
        return Err("IPC server is not running".into());
    }
    RUNNING.store(false, Ordering::SeqCst);
    CONNECTED.store(false, Ordering::SeqCst);
    if let Ok(mut guard) = TO_IO_TX.lock() {
        *guard = None;
    }
    if let Ok(mut guard) = IO_HANDLE.lock() {
        if let Some(handle) = guard.take() {
            let _ = handle.join();
        }
    }
    Ok(())
}

/// Returns whether the IPC server is currently listening.
#[frb]
pub fn ipc_server_status() -> bool {
    RUNNING.load(Ordering::SeqCst)
}

/// Returns whether a client (Go core) is currently connected.
#[frb]
pub fn is_ipc_connected() -> bool {
    CONNECTED.load(Ordering::SeqCst)
}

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

// ── Internal helpers ─────────────────────────────────────────────────────────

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

/// Whether this generation is still the active one. Used on every exit path
/// to prevent stale threads from corrupting the new server's global state.
fn is_current_gen(my_gen: u64) -> bool {
    GENERATION.load(Ordering::SeqCst) == my_gen
}

fn io_loop(name: String, sink: StreamSink<Vec<u8>, SseCodec>) {
    let my_gen = GENERATION.load(Ordering::SeqCst);

    let fs_name = match name.clone().to_fs_name::<GenericFilePath>() {
        Ok(n) => n,
        Err(e) => {
            let _ = sink.add(make_frame(TYPE_ERROR, format!("name error: {e}").as_bytes()));
            if is_current_gen(my_gen) {
                RUNNING.store(false, Ordering::SeqCst);
            }
            return;
        }
    };

    let listener = match ListenerOptions::new().name(fs_name).create_sync() {
        Ok(l) => l,
        Err(e) => {
            let _ = sink.add(make_frame(TYPE_ERROR, format!("bind error: {e}").as_bytes()));
            if is_current_gen(my_gen) {
                RUNNING.store(false, Ordering::SeqCst);
            }
            return;
        }
    };

    if let Err(e) = listener.set_nonblocking(ListenerNonblockingMode::Accept) {
        let _ = sink.add(make_frame(
            TYPE_ERROR,
            format!("set_nonblocking error: {e}").as_bytes(),
        ));
        if is_current_gen(my_gen) {
            RUNNING.store(false, Ordering::SeqCst);
        }
        return;
    }

    let _ = sink.add(make_frame(TYPE_READY, &[]));

    while RUNNING.load(Ordering::SeqCst) {
        let stream = match listener.accept() {
            Ok(s) => s,
            Err(e) if e.kind() == io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(100));
                continue;
            }
            Err(e) => {
                if RUNNING.load(Ordering::SeqCst) {
                    let _ = sink.add(
                        make_frame(TYPE_ERROR, format!("accept error: {e}").as_bytes()),
                    );
                }
                break;
            }
        };

        if let Err(e) = stream.set_nonblocking(false) {
            let _ = sink.add(
                make_frame(TYPE_ERROR, format!("stream nonblocking error: {e}").as_bytes()),
            );
            continue;
        }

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

    // Only mutate global state if we're still the active generation.
    // restart_ipc_server bumps GENERATION before spawning the new thread,
    // so a stale thread will see is_current_gen == false and skip cleanup.
    if is_current_gen(my_gen) {
        RUNNING.store(false, Ordering::SeqCst);
        if let Ok(mut guard) = TO_IO_TX.lock() {
            *guard = None;
        }
        cleanup_socket(&name);
        if let Ok(mut guard) = IO_HANDLE.lock() {
            *guard = None;
        }
    }
}
