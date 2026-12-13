//! Rank indices, per-rank card counts and short lists of ranks.

/// Number of ranks, including the two jokers; the length of a count vector.
pub const COUNT: usize = 15;
/// The rank below which bots count a card as low.
pub const TEN: usize = 7;
/// The rank above King, and the last a chain reaches by default.
pub const ACE: usize = 11;
/// The highest non-joker rank, and the highest a wild card stands in for.
pub const TWO: usize = 12;
/// Small joker; with the big joker it makes the rocket.
pub const SMALL_JOKER: usize = 13;
/// The highest rank.
pub const BIG_JOKER: usize = 14;
/// Value meaning no rank.
pub const INVALID: i32 = -1;

/// Card counts by rank, rank 0 (the 3) first.
pub type Counts = [u8; COUNT];

/// Bits one rank's count takes in a count key.
const KEY_BITS: u32 = 4;
/// Mask for one rank's count in a count key.
const KEY_MASK: u64 = 0xF;

/// Packs counts into one integer, 4 bits per rank, rank 0 lowest. A count above 15 spills
/// into the next rank, as `CountKey.encode` does.
pub fn count_key(counts: &Counts) -> u64 {
    let mut key: u64 = 0;
    for (rank, &count) in counts.iter().enumerate() {
        key |= u64::from(count) << (rank as u32 * KEY_BITS);
    }
    key
}

/// Unpacks a count key into counts.
pub fn counts_of_key(key: u64) -> Counts {
    let mut counts = [0; COUNT];
    for (rank, count) in counts.iter_mut().enumerate() {
        *count = ((key >> (rank as u32 * KEY_BITS)) & KEY_MASK) as u8;
    }
    counts
}

/// Returns a bit mask with a bit set for each rank that has a card.
pub fn mask_of(counts: &Counts) -> u32 {
    let mut mask = 0;
    for (rank, &count) in counts.iter().enumerate() {
        if count > 0 {
            mask |= 1 << rank;
        }
    }
    mask
}

/// Returns the number of cards in `counts`.
pub fn total(counts: &Counts) -> i32 {
    counts.iter().map(|&count| i32::from(count)).sum()
}

/// A list of at most `COUNT` ranks, kept in the order they were added.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct RankList {
    len: u8,
    items: [u8; COUNT],
}

impl RankList {
    /// Returns an empty list.
    pub fn new() -> Self {
        Self::default()
    }

    /// Returns the list of `ranks`, in order.
    pub fn from_slice(ranks: &[u8]) -> Self {
        let mut list = Self::new();
        for &rank in ranks {
            list.push(rank);
        }
        list
    }

    /// Appends `rank`.
    pub fn push(&mut self, rank: u8) {
        self.items[self.len as usize] = rank;
        self.len += 1;
    }

    /// Removes the rank at `index`, keeping the order of the rest.
    pub fn remove(&mut self, index: usize) {
        let len = self.len as usize;
        self.items.copy_within(index + 1..len, index);
        self.len -= 1;
    }

    /// Returns the number of ranks held.
    pub fn len(&self) -> usize {
        self.len as usize
    }

    /// Returns true when the list holds no rank.
    pub fn is_empty(&self) -> bool {
        self.len == 0
    }

    /// Returns the ranks as a slice.
    pub fn as_slice(&self) -> &[u8] {
        &self.items[..self.len as usize]
    }

    /// Returns the index of the first `rank`, if present.
    pub fn find(&self, rank: u8) -> Option<usize> {
        self.as_slice().iter().position(|&held| held == rank)
    }

    /// Returns true when `rank` is in the list.
    pub fn contains(&self, rank: u8) -> bool {
        self.find(rank).is_some()
    }

    /// Keeps only the first `len` ranks.
    pub fn truncate(&mut self, len: usize) {
        self.len = self.len.min(len as u8);
    }

    /// Sorts the ranks by `key`.
    pub fn sort_by_key<K: Ord>(&mut self, key: impl FnMut(&u8) -> K) {
        self.items[..self.len as usize].sort_by_key(key);
    }

    /// Returns the rank at `index`.
    pub fn get(&self, index: usize) -> u8 {
        self.as_slice()[index]
    }
}
