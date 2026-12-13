//! The plays with kickers: airplanes with single wings and fours with two kickers, and the
//! kicker pools they draw from.

use super::{FOUR_TWO_KICKERS, Generator, ROCKET_MASK};
use crate::pattern::{self, Kind};
use crate::ranks::{self, RankList};

impl Generator<'_> {
    pub(super) fn single_wings(&mut self, start: usize, length: i32, body: i32) {
        if !self.rules.single_wings_allowed {
            return;
        }
        let kind = Kind::AirplaneSingles;
        let pool = self.wing_pool(start, length, pattern::SINGLE_WIDTH);
        let slots = length as usize;
        self.kicker_sets(
            kind,
            start,
            length,
            body,
            &pool,
            slots,
            pattern::SINGLE_WIDTH,
        );
        if self.rules.single_wings_may_pair && length % pattern::PAIR_WIDTH == 0 {
            let pair_slots = (length / pattern::PAIR_WIDTH) as usize;
            let pairs = self.wing_pool(start, length, pattern::PAIR_WIDTH);
            self.kicker_sets(
                kind,
                start,
                length,
                body,
                &pairs,
                pair_slots,
                pattern::PAIR_WIDTH,
            );
        }
    }

    // Returns the ranks outside the chain that hold enough cards to be a wing.
    pub(super) fn wing_pool(&mut self, start: usize, length: i32, width: i32) -> RankList {
        let present = self.present;
        let end = start + length as usize;
        let mut pool = RankList::new();
        for &rank in present.as_slice() {
            let rank_index = rank as usize;
            let in_chain = rank_index >= start && rank_index < end;
            if in_chain || !self.holds(rank_index, width) {
                continue;
            }
            if rank_index >= ranks::TWO && !self.rules.joker_or_two_may_be_wing {
                continue;
            }
            pool.push(rank);
        }
        let mut excluded: i64 = ((1 << length) - 1) << start;
        if !self.rules.joker_or_two_may_be_wing {
            excluded |= !((1 << ranks::TWO) - 1);
        }
        self.offered_pool(pool, excluded, length as usize, width)
    }

    // Adds one play per way to pick `slots` ranks from the pool, each repeated `width` times.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn kicker_sets(
        &mut self,
        kind: Kind,
        main: usize,
        chain: i32,
        body: i32,
        pool: &RankList,
        slots: usize,
        width: i32,
    ) {
        let mut picks = [0usize; ranks::COUNT];
        let mut depth: isize = 0;
        let mut next: usize = 0;
        while depth >= 0 {
            let level = depth as usize;
            if level == slots {
                self.add_kicker_set(kind, main, chain, body, pool, &picks[..slots], width);
                depth -= 1;
                if depth >= 0 {
                    next = picks[depth as usize] + 1;
                }
            } else if next as isize > pool.len() as isize - (slots - level) as isize {
                depth -= 1;
                if depth >= 0 {
                    next = picks[depth as usize] + 1;
                }
            } else {
                picks[level] = next;
                depth += 1;
                next += 1;
            }
        }
    }

    #[allow(clippy::too_many_arguments)]
    pub(super) fn add_kicker_set(
        &mut self,
        kind: Kind,
        main: usize,
        chain: i32,
        body: i32,
        pool: &RankList,
        picks: &[usize],
        width: i32,
    ) {
        let mut kickers = [0u8; ranks::COUNT];
        let mut mask: i64 = 0;
        let mut wild_alone = 0;
        for &pick in picks {
            let rank = pool.get(pick) as usize;
            if self
                .supply
                .as_ref()
                .is_some_and(|supply| supply.natural[rank] == 0)
            {
                wild_alone += 1;
            }
            mask |= 1 << rank;
            kickers[rank] += width as u8;
        }
        if width == pattern::SINGLE_WIDTH
            && mask & ROCKET_MASK == ROCKET_MASK
            && !self.rules.rocket_may_be_kicker
        {
            return;
        }
        // Kickers made only of wild cards take the offered ranks in order, so no two plays
        // differ only in what such a kicker reads as.
        if let Some(supply) = self.supply.as_ref() {
            for index in 0..wild_alone {
                if mask & (1 << supply.offered.get(index)) == 0 {
                    return;
                }
            }
        }
        let cards = body + picks.len() as i32 * width;
        self.add(kind, main as i32, chain, cards, kickers);
    }

    pub(super) fn four_two_singles(&mut self) {
        let four = pattern::MIN_BOMB_WIDTH;
        if !self.rules.four_two_singles_allowed {
            return;
        }
        let kind = Kind::FourTwoSingles;
        let present = self.present;
        for &rank in present.as_slice() {
            let rank = rank as usize;
            if !self.holds(rank, four) || !self.maps_above_floor(rank) {
                continue;
            }
            if !self.own_or_natural(rank, four) {
                continue;
            }
            let pool = self.kicker_pool(rank, pattern::SINGLE_WIDTH);
            self.kicker_sets(kind, rank, 1, four, &pool, FOUR_TWO_KICKERS, 1);
            if self.rules.four_two_singles_may_share_rank {
                let pairs = self.kicker_pool(rank, pattern::PAIR_WIDTH);
                self.kicker_sets(kind, rank, 1, four, &pairs, 1, pattern::PAIR_WIDTH);
            }
        }
    }

    pub(super) fn four_two_pairs(&mut self) {
        let four = pattern::MIN_BOMB_WIDTH;
        if !self.rules.four_two_pairs_allowed {
            return;
        }
        let kind = Kind::FourTwoPairs;
        let present = self.present;
        for &rank in present.as_slice() {
            let rank = rank as usize;
            let quad = self.holds(rank, four) && self.own_or_natural(rank, four);
            if quad && self.maps_above_floor(rank) {
                let pool = self.kicker_pool(rank, pattern::PAIR_WIDTH);
                let width = pattern::PAIR_WIDTH;
                self.kicker_sets(kind, rank, 1, four, &pool, FOUR_TWO_KICKERS, width);
            }
        }
    }

    pub(super) fn kicker_pool(&mut self, body_rank: usize, width: i32) -> RankList {
        let present = self.present;
        let mut pool = RankList::new();
        for &rank in present.as_slice() {
            if rank as usize != body_rank && self.holds(rank as usize, width) {
                pool.push(rank);
            }
        }
        self.offered_pool(pool, 1 << body_rank, FOUR_TWO_KICKERS, width)
    }

    pub(super) fn offered_pool(
        &mut self,
        pool: RankList,
        excluded: i64,
        slots: usize,
        width: i32,
    ) -> RankList {
        match self.supply.as_mut() {
            None => pool,
            Some(supply) => supply.offered_pool(&pool, excluded, slots, width),
        }
    }

    pub(super) fn own_or_natural(&self, rank: usize, width: i32) -> bool {
        self.supply
            .as_ref()
            .is_none_or(|supply| supply.fills_own(rank, width))
    }

    pub(super) fn offer_wild_kickers(&mut self, excluded: i64, slots: usize) {
        if let Some(supply) = self.supply.as_mut() {
            supply.offer(excluded, slots);
        }
    }

    pub(super) fn kicker_offered(&self, rank: usize, slots: usize) -> bool {
        self.supply
            .as_ref()
            .is_none_or(|supply| supply.is_offered(rank, slots))
    }
}
