//! One play read as ranks, with its comparison key, as `Pattern` holds it.

use crate::ranks::{self, Counts};
use crate::rules::RuleSet;

/// Play shapes, from a pass up to the rocket, numbered as `Pattern.Type`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[repr(u8)]
pub enum Kind {
    Pass,
    Single,
    Pair,
    Trio,
    TrioSingle,
    TrioPair,
    Straight,
    PairChain,
    Airplane,
    AirplaneSingles,
    AirplanePairs,
    FourTwoSingles,
    FourTwoPairs,
    Bomb,
    Rocket,
}

/// Number of play kinds, the length of a table indexed by `Kind`.
pub const KIND_COUNT: usize = Kind::ALL.len();

impl Kind {
    const ALL: [Kind; 15] = [
        Kind::Pass,
        Kind::Single,
        Kind::Pair,
        Kind::Trio,
        Kind::TrioSingle,
        Kind::TrioPair,
        Kind::Straight,
        Kind::PairChain,
        Kind::Airplane,
        Kind::AirplaneSingles,
        Kind::AirplanePairs,
        Kind::FourTwoSingles,
        Kind::FourTwoPairs,
        Kind::Bomb,
        Kind::Rocket,
    ];

    /// Returns the kind numbered `value`, if any.
    pub fn from_index(value: i64) -> Option<Kind> {
        usize::try_from(value)
            .ok()
            .and_then(|index| Self::ALL.get(index).copied())
    }
}

/// Cards of one rank in a single.
pub const SINGLE_WIDTH: i32 = 1;
/// Cards of one rank in a pair.
pub const PAIR_WIDTH: i32 = 2;
/// Cards of one rank in a trio.
pub const TRIO_WIDTH: i32 = 3;
/// Fewest cards of one rank that make a bomb.
pub const MIN_BOMB_WIDTH: i32 = 4;

const KEY_RANK_BITS: u32 = 8;
/// Bit offset of the chain length in a play key.
pub const KEY_CHAIN_SHIFT: u32 = 8;
/// Bit offset of the card count in a play key.
pub const KEY_COUNT_SHIFT: u32 = 16;
/// Bit offset of the play type in a play key.
pub const KEY_TYPE_SHIFT: u32 = 24;
const IDENTITY_TYPE_SHIFT: u32 = 60;

/// One play. Kickers are kept as counts per rank, which is all a rollout reads of them.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Pattern {
    /// Shape of the play.
    pub kind: Kind,
    /// Base rank of the body; for a chain its lowest rank; `ranks::INVALID` for a pass.
    pub main_rank: i32,
    /// Number of ranks the body spans.
    pub chain_length: i32,
    /// Number of cards the play spends.
    pub card_count: i32,
    /// Kicker cards per rank.
    pub kickers: Counts,
    /// Number of kicker cards.
    pub kicker_count: i32,
    /// Comparison key: type, card count, chain length and effective main rank.
    pub key: i64,
    /// Printed counts spent, when a wild card stands in; otherwise `None`.
    pub spent: Option<Counts>,
    /// True when the playing seat holds the main rank wild.
    pub main_wild: bool,
}

impl Pattern {
    /// Returns a play keyed at `effective_main`, with no stand-ins.
    pub fn new(
        kind: Kind,
        main_rank: i32,
        chain_length: i32,
        card_count: i32,
        kickers: Counts,
        effective_main: i32,
    ) -> Self {
        let key = (i64::from(kind as u8) << KEY_TYPE_SHIFT)
            | (i64::from(card_count) << KEY_COUNT_SHIFT)
            | (i64::from(chain_length) << KEY_CHAIN_SHIFT)
            | i64::from(effective_main);
        Self {
            kind,
            main_rank,
            chain_length,
            card_count,
            kicker_count: ranks::total(&kickers),
            kickers,
            key,
            spent: None,
            main_wild: false,
        }
    }

    /// Returns a pass.
    pub fn pass() -> Self {
        Self::new(Kind::Pass, ranks::INVALID, 0, 0, [0; ranks::COUNT], 0)
    }

    /// Returns a copy compared at a new effective rank.
    pub fn rekeyed(&self, effective_main: i32) -> Self {
        let mut result = Self::new(
            self.kind,
            self.main_rank,
            self.chain_length,
            self.card_count,
            self.kickers,
            effective_main,
        );
        result.spent = self.spent;
        result.main_wild = self.main_wild;
        result
    }

    /// Returns the play with `main_wild` set from the reading seat's rules.
    pub fn read_under(mut self, rules: &RuleSet) -> Self {
        self.main_wild = rules.is_wild(self.main_rank);
        self
    }

    /// Returns the key without its rank: type, card count and chain length.
    pub fn shape(&self) -> i64 {
        self.key >> KEY_RANK_BITS
    }

    /// Returns the main rank the key compares.
    pub fn effective_rank(&self) -> i32 {
        (self.key & ((1 << KEY_RANK_BITS) - 1)) as i32
    }

    /// Returns true for a bomb or the rocket.
    pub fn is_bomb(&self) -> bool {
        matches!(self.kind, Kind::Bomb | Kind::Rocket)
    }

    /// Returns the number of cards per rank in the body.
    pub fn body_width(&self) -> i32 {
        if self.chain_length == 0 {
            return 0;
        }
        (self.card_count - self.kicker_count) / self.chain_length
    }

    /// Returns the counts of the reading: every card as the rank it stands for.
    pub fn counts(&self) -> Counts {
        let mut result = [0; ranks::COUNT];
        if self.kind == Kind::Rocket {
            result[ranks::SMALL_JOKER] = 1;
            result[ranks::BIG_JOKER] = 1;
            return result;
        }
        let width = self.body_width() as u8;
        for offset in 0..self.chain_length {
            result[(self.main_rank + offset) as usize] = width;
        }
        for (count, &kicker) in result.iter_mut().zip(self.kickers.iter()) {
            *count = count.wrapping_add(kicker);
        }
        result
    }

    /// Returns the printed counts of the cards the play spends.
    pub fn spent_counts(&self) -> Counts {
        self.spent.unwrap_or_else(|| self.counts())
    }

    /// Returns the fewest cards that stand in for a rank other than their own.
    pub fn stand_ins(&self) -> i32 {
        let Some(spent) = self.spent else {
            return 0;
        };
        let reading = self.counts();
        reading
            .iter()
            .zip(spent.iter())
            .map(|(&read, &paid)| (i32::from(read) - i32::from(paid)).max(0))
            .sum()
    }

    /// Returns an identity equal only for the same type and the same reading.
    pub fn identity(&self) -> u64 {
        ranks::count_key(&self.counts()) | (u64::from(self.kind as u8) << IDENTITY_TYPE_SHIFT)
    }

    /// Returns true for the same reading, whatever cards spend it and whatever scale its key
    /// was read on.
    pub fn same_reading(&self, other: &Pattern) -> bool {
        self.shape() == other.shape()
            && self.main_rank == other.main_rank
            && self.identity() == other.identity()
    }
}
