//! The decomposer's memo: scores by position, stored until a cap is reached.

use std::collections::HashMap;
use std::hash::{BuildHasherDefault, Hasher};

/// A multiplicative hasher for integer keys, as rustc's FxHasher.
#[derive(Default)]
pub struct IntHasher {
    hash: u64,
}

const SEED: u64 = 0x51_7c_c1_b7_27_22_0a_95;

impl Hasher for IntHasher {
    fn finish(&self) -> u64 {
        self.hash
    }

    fn write(&mut self, bytes: &[u8]) {
        for &byte in bytes {
            self.write_u64(u64::from(byte));
        }
    }

    fn write_u64(&mut self, word: u64) {
        self.hash = (self.hash.rotate_left(5) ^ word).wrapping_mul(SEED);
    }
}

/// Scores keyed by a memo code and a position key. Counts its stores and stops storing at
/// `cap`, as the GDScript memo does, and keeps every score it stored.
pub struct Memo {
    scores: HashMap<(u64, u64), i64, BuildHasherDefault<IntHasher>>,
    stored: usize,
    cap: usize,
}

impl Memo {
    /// Returns an empty memo that stores at most `cap` scores.
    pub fn new(cap: usize) -> Self {
        Self {
            scores: HashMap::default(),
            stored: 0,
            cap,
        }
    }

    /// Returns the score stored for the position, if any.
    pub fn get(&self, code: u64, key: u64) -> Option<i64> {
        self.scores.get(&(code, key)).copied()
    }

    /// Empties the memo and its count of stores, keeping its storage.
    pub fn clear(&mut self) {
        self.scores.clear();
        self.stored = 0;
    }

    /// Stores a score unless the memo is full.
    pub fn store(&mut self, code: u64, key: u64, score: i64) {
        if self.stored < self.cap {
            self.scores.insert((code, key), score);
            self.stored += 1;
        }
    }
}
