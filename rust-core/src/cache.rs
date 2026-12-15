use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};

const MAX_CACHE_ENTRIES: usize = 512;
const MAX_CACHE_BYTES: usize = 2 * 1024 * 1024;

struct CacheState {
    entries: HashMap<String, String>,
    total_bytes: usize,
}

static CACHE: OnceLock<Mutex<CacheState>> = OnceLock::new();

fn cache() -> &'static Mutex<CacheState> {
    CACHE.get_or_init(|| {
        Mutex::new(CacheState {
            entries: HashMap::with_capacity(32),
            total_bytes: 0,
        })
    })
}

pub fn put(key: String, value: String) -> bool {
    let delta = key.len() + value.len();
    if delta > MAX_CACHE_BYTES {
        return false;
    }

    let mut guard = cache().lock().unwrap_or_else(|e| e.into_inner());
    if let Some(prev) = guard.entries.remove(&key) {
        guard.total_bytes = guard.total_bytes.saturating_sub(key.len() + prev.len());
    }

    while (guard.entries.len() >= MAX_CACHE_ENTRIES || guard.total_bytes + delta > MAX_CACHE_BYTES)
        && !guard.entries.is_empty()
    {
        if let Some(evict_key) = guard.entries.keys().next().cloned() {
            if let Some(old) = guard.entries.remove(&evict_key) {
                guard.total_bytes = guard.total_bytes.saturating_sub(evict_key.len() + old.len());
            }
        } else {
            break;
        }
    }

    guard.entries.insert(key, value);
    guard.total_bytes += delta;
    true
}

pub fn get(key: &str) -> Option<String> {
    let guard = cache().lock().unwrap_or_else(|e| e.into_inner());
    guard.entries.get(key).cloned()
}

pub fn clear() {
    let mut guard = cache().lock().unwrap_or_else(|e| e.into_inner());
    guard.entries.clear();
    guard.entries.shrink_to(32);
    guard.total_bytes = 0;
}

pub fn stats() -> (usize, usize) {
    let guard = cache().lock().unwrap_or_else(|e| e.into_inner());
    (guard.entries.len(), guard.total_bytes)
}
