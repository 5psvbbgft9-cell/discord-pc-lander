use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};

const MAX_CACHE_ENTRIES: usize = 512;

struct CacheState {
    entries: HashMap<String, String>,
    total_bytes: usize,
}

static CACHE: OnceLock<Mutex<CacheState>> = OnceLock::new();

fn cache() -> &'static Mutex<CacheState> {
    CACHE.get_or_init(|| {
        Mutex::new(CacheState {
            entries: HashMap::with_capacity(64),
            total_bytes: 0,
        })
    })
}

pub fn put(key: String, value: String) -> bool {
    let mut guard = cache().lock().unwrap_or_else(|e| e.into_inner());
    if guard.entries.len() >= MAX_CACHE_ENTRIES && !guard.entries.contains_key(&key) {
        if let Some(evict_key) = guard.entries.keys().next().cloned() {
            if let Some(old) = guard.entries.remove(&evict_key) {
                guard.total_bytes = guard.total_bytes.saturating_sub(evict_key.len() + old.len());
            }
        }
    }

    let delta = key.len() + value.len();
    if let Some(prev) = guard.entries.insert(key.clone(), value) {
        guard.total_bytes = guard.total_bytes.saturating_sub(key.len() + prev.len());
    }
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
    guard.total_bytes = 0;
}

pub fn stats() -> (usize, usize) {
    let guard = cache().lock().unwrap_or_else(|e| e.into_inner());
    (guard.entries.len(), guard.total_bytes)
}
