//! A hand's cards split into natural and wild cards, and how a reading is spent from them,
//! as `WildSupply` does it.

use crate::pattern::{Kind, Pattern};
use crate::ranks::{self, Counts, RankList};
use crate::rules::RuleSet;

/// The natural and wild cards of one hand, with the kicker offers move generation makes.
pub struct WildSupply {
    /// Printed counts with every wild rank set to zero.
    pub natural: Counts,
    /// Printed counts of the wild ranks only.
    pub wild: Counts,
    /// Total wild cards.
    pub total: i32,
    /// Wild ranks held, in the order stand-ins are taken from them.
    pub order: RankList,
    /// True in lean generation, which leaves out plays `is_lean` refuses.
    pub lean: bool,
    /// The ranks a kicker made only of wild cards may read as, in order.
    pub offered: RankList,
}

impl WildSupply {
    /// Returns the supply for `counts`, or `None` when they hold no wild card.
    pub fn of(counts: &Counts, rules: &RuleSet) -> Option<Self> {
        let wild_ranks = rules.wild_ranks.as_slice();
        if wild_ranks.is_empty() {
            return None;
        }
        let held: i32 = wild_ranks
            .iter()
            .map(|&rank| i32::from(counts[rank as usize]))
            .sum();
        if held == 0 {
            return None;
        }
        let mut natural = *counts;
        let mut wild = [0; ranks::COUNT];
        let mut total = 0;
        let mut order = RankList::new();
        for &rank in wild_ranks {
            let rank_index = rank as usize;
            wild[rank_index] = natural[rank_index];
            natural[rank_index] = 0;
            total += i32::from(wild[rank_index]);
            if wild[rank_index] > 0 {
                order.push(rank);
            }
        }
        // Fewer cards first, then the lower rank: a total order, so the engine's unstable
        // sort cannot leave ties in another order.
        order.sort_by_key(|&rank| (wild[rank as usize], rank));
        Some(Self {
            natural,
            wild,
            total,
            order,
            lean: false,
            offered: RankList::new(),
        })
    }

    /// Returns the cards that can read as each rank: its natural cards plus every wild card,
    /// for ranks 3 to 2.
    pub fn available(&self) -> Counts {
        let mut result = self.natural;
        for count in result.iter_mut().take(ranks::TWO + 1) {
            *count = count.wrapping_add(self.total as u8);
        }
        result
    }

    /// Returns the printed counts that spend `reading`, or `None` when these cards cannot.
    pub fn fill(&self, reading: &Counts) -> Option<Counts> {
        let mut printed = [0u8; ranks::COUNT];
        let mut left = self.wild;
        let mut placed = 0;
        let mut standing = 0;
        for rank in 0..ranks::COUNT {
            let wanted = i32::from(reading[rank]);
            if wanted == 0 {
                continue;
            }
            let natural = i32::from(self.natural[rank]);
            let own = wanted.min(natural + i32::from(left[rank]));
            printed[rank] = printed[rank].wrapping_add(own as u8);
            placed += own;
            left[rank] = (i32::from(left[rank]) - (own - natural).max(0)) as u8;
            if wanted > own && rank > ranks::TWO {
                return None;
            }
            standing += wanted - own;
        }
        if placed == 0 {
            return None;
        }
        for &rank in self.order.as_slice() {
            let rank = rank as usize;
            let taken = standing.min(i32::from(left[rank]));
            printed[rank] = printed[rank].wrapping_add(taken as u8);
            standing -= taken;
        }
        if standing > 0 { None } else { Some(printed) }
    }

    /// Returns the ranks a kicker made only of wild cards may read as, in offer order,
    /// leaving out ranks set in `excluded`.
    fn wild_only(&self, excluded: i64) -> RankList {
        let mut result = RankList::new();
        for &rank in self.order.as_slice() {
            if excluded & (1 << rank) == 0 {
                result.push(rank);
            }
        }
        for rank in 0..=ranks::TWO {
            if self.natural[rank] == 0 && self.wild[rank] == 0 && excluded & (1 << rank) == 0 {
                result.push(rank as u8);
            }
        }
        result
    }

    /// Offers the first `slots` ranks of `wild_only` as readings of a wild-only kicker.
    pub fn offer(&mut self, excluded: i64, slots: usize) {
        let mut offered = self.wild_only(excluded);
        offered.truncate(slots);
        self.offered = offered;
    }

    /// Returns true for a rank with natural cards, or one of the first `slots` offered.
    pub fn is_offered(&self, rank: usize, slots: usize) -> bool {
        if self.natural[rank] > 0 {
            return true;
        }
        self.offered
            .find(rank as u8)
            .is_some_and(|position| position < slots)
    }

    /// Returns true outside lean generation; in it, true when the rank's own cards fill
    /// `width`.
    pub fn fills_own(&self, rank: usize, width: i32) -> bool {
        !self.lean || i32::from(self.natural[rank]) + i32::from(self.wild[rank]) >= width
    }

    /// Returns the ranks of `pool` a kicker of `width` may be.
    pub fn offered_pool(
        &mut self,
        pool: &RankList,
        excluded: i64,
        slots: usize,
        width: i32,
    ) -> RankList {
        self.offer(excluded, slots);
        let mut kept = RankList::new();
        for &rank in pool.as_slice() {
            if self.is_offered(rank as usize, slots) && self.fills_own(rank as usize, width) {
                kept.push(rank);
            }
        }
        kept
    }
}

/// Returns false for a play a bot never needs: a wild card standing in for a kicker, or a
/// four with two whose four needs a stand-in.
pub fn is_lean(play: &Pattern) -> bool {
    let Some(spent) = play.spent else {
        return true;
    };
    let four_two = matches!(play.kind, Kind::FourTwoSingles | Kind::FourTwoPairs);
    let reading = play.counts();
    for rank in 0..ranks::COUNT {
        if reading[rank] > spent[rank] && (four_two || !is_body(rank as i32, play)) {
            return false;
        }
    }
    true
}

/// Returns true when a card of `rank` is body, not kicker. Every card of a rocket is body.
fn is_body(rank: i32, play: &Pattern) -> bool {
    if play.kind == Kind::Rocket {
        return true;
    }
    rank >= play.main_rank && rank < play.main_rank + play.chain_length
}
