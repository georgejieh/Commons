//! The rules and rank orders each seat plays under, before and after a bomb in the trick,
//! as a `BotTable` built for one seat holds them.

use crate::ranks::Counts;

/// Number of seats at the table.
pub const SEATS: usize = 3;

/// One seat's rules and orders.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SeatTable {
    /// Index of the seat's rules in the decision's rule sets.
    pub rules: usize,
    /// The seat's rank order: the position of each printed rank, low to high.
    pub rank_map: Counts,
    /// The seat's standings, on the scale play keys share.
    pub standing: Counts,
}

/// Every seat's tables. A uniform table holds one entry that every seat plays under;
/// otherwise there is one per seat before a bomb, then one per seat after.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Table {
    /// The seat tables: one, or `2 * SEATS`.
    pub seats: Vec<SeatTable>,
    /// True when the trick on the table has had a bomb.
    pub bombed: bool,
}

impl Table {
    /// Returns the table seat `seat` plays under, before or after a bomb.
    pub fn seat(&self, seat: usize, after_bomb: bool) -> &SeatTable {
        if self.seats.len() == 1 {
            return &self.seats[0];
        }
        &self.seats[index(seat, after_bomb)]
    }
}

/// Returns where seat `seat`'s table sits, before a bomb or after one.
pub fn index(seat: usize, after_bomb: bool) -> usize {
    if after_bomb { SEATS + seat } else { seat }
}
