use flate2::{Decompress, FlushDecompress, Status};

/// Discord Gateway `zlib-stream` sync flush suffix (RFC 1950 / Z_SYNC_FLUSH).
pub const ZLIB_SUFFIX: [u8; 4] = [0x00, 0x00, 0xFF, 0xFF];

/// Incremental `zlib-stream` decompressor for a single Discord Gateway WebSocket session.
///
/// Binary WebSocket frames are buffered until the 4-byte `ZLIB_SUFFIX` arrives, then
/// decompressed continuously against the persistent zlib dictionary state.
pub struct ZlibStreamInflater {
    decompressor: Decompress,
    buffer: Vec<u8>,
}

impl Default for ZlibStreamInflater {
    fn default() -> Self {
        Self::new()
    }
}

impl ZlibStreamInflater {
    pub fn new() -> Self {
        Self {
            decompressor: Decompress::new(true),
            buffer: Vec::with_capacity(16 * 1024),
        }
    }

    /// Resets the decompression context (used when opening a fresh Gateway WebSocket).
    #[allow(dead_code)]
    pub fn reset(&mut self) {
        self.decompressor.reset(true);
        self.buffer.clear();
    }

    /// Feeds a binary WebSocket payload chunk.
    ///
    /// Returns `Ok(Some(utf8_string))` when a complete flushed gateway message is available,
    /// `Ok(None)` when waiting for continuation frames before the `ZLIB_SUFFIX`, or
    /// `Err(reason)` if decompression or UTF-8 decoding fails.
    pub fn push_frame(&mut self, chunk: &[u8]) -> Result<Option<String>, String> {
        self.buffer.extend_from_slice(chunk);

        if self.buffer.len() < 4 || !self.buffer.ends_with(&ZLIB_SUFFIX) {
            return Ok(None);
        }

        let input = std::mem::take(&mut self.buffer);
        let mut output = Vec::with_capacity(input.len().saturating_mul(4).max(1024));
        let mut scratch = [0u8; 8192];
        let mut consumed = 0usize;

        loop {
            let before_in = self.decompressor.total_in();
            let before_out = self.decompressor.total_out();

            let status = self
                .decompressor
                .decompress(&input[consumed..], &mut scratch, FlushDecompress::Sync)
                .map_err(|err| format!("zlib-stream decompress error: {}", err))?;

            let read_now = (self.decompressor.total_in() - before_in) as usize;
            let written_now = (self.decompressor.total_out() - before_out) as usize;

            consumed += read_now;
            if written_now > 0 {
                output.extend_from_slice(&scratch[..written_now]);
            }

            match status {
                Status::StreamEnd => break,
                Status::Ok => {
                    if consumed >= input.len() && written_now < scratch.len() {
                        break;
                    }
                    if read_now == 0 && written_now == 0 {
                        break;
                    }
                }
                Status::BufError => {
                    if consumed >= input.len() || (read_now == 0 && written_now == 0) {
                        break;
                    }
                }
            }
        }

        String::from_utf8(output)
            .map(Some)
            .map_err(|err| format!("zlib-stream UTF-8 decode error: {}", err))
    }
}
