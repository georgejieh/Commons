//! Scores the cards left outside chains in closed form, as `DecompositionLeaf` does: bombs,
//! rocket and trios, plus the singles and pairs the trios and airplanes cannot carry.

use crate::decomposer::{HAND_SHIFT, LOW_SINGLE_SHIFT, PLANE_LENGTH_SHIFT};
use crate::pattern::{self, Kind, Pattern};
use crate::ranks::{self, Counts, RankList};
use crate::rules::RuleSet;

/// What an airplane carries as wings.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Wing {
    None,
    Singles,
    Pairs,
    PairsInSingleSlots,
}

/// Rank below which a leftover single counts as low.
const LOW_LIMIT_RANK: usize = ranks::TEN;
/// Most airplanes a leaf can hold; each takes at least three cards.
const MAX_PLANES: usize = 24;

/// The leaf scorer of one decomposer, with the rank groups of its last read.
pub struct Leaf<'a> {
    rules: &'a RuleSet,
    rank_map: Counts,
    singles: RankList,
    pairs: RankList,
    trios: RankList,
    bombs: RankList,
    has_rocket: bool,
    best_wings: [Wing; MAX_PLANES],
    best_absorbed: i32,
    best_low: i32,
    wings: [Wing; MAX_PLANES],
}

impl<'a> Leaf<'a> {
    /// Returns a leaf scorer for `rules` and the seat's rank order.
    pub fn new(rules: &'a RuleSet, rank_map: Counts) -> Self {
        Self {
            rules,
            rank_map,
            singles: RankList::new(),
            pairs: RankList::new(),
            trios: RankList::new(),
            bombs: RankList::new(),
            has_rocket: false,
            best_wings: [Wing::None; MAX_PLANES],
            best_absorbed: -1,
            best_low: -1,
            wings: [Wing::None; MAX_PLANES],
        }
    }

    /// Scores `counts`, the cards left outside chains, given the chosen airplanes; lower is
    /// better.
    pub fn read(&mut self, counts: &Counts, planes: &[i32]) -> i64 {
        self.sort_ranks(counts);
        self.plan_wings(planes);
        let mut strength = self.whole_group_strength();
        let mut groups_left = self.bombs.len() as i64 + self.trios.len() as i64;
        groups_left += i64::from(self.has_rocket);
        let loose = self.loose_singles(planes);
        let spare_pairs = self.loose_pairs(planes);
        let free_singles = self.trios.len().min(loose.len());
        let free_pairs = (self.trios.len() - free_singles).min(spare_pairs.len());
        let mut low_left: i64 = 0;
        for &rank in &loose.as_slice()[free_singles..] {
            groups_left += 1;
            strength += i64::from(self.rank_map[rank as usize]);
            if self.rank_map[rank as usize] < self.rank_map[LOW_LIMIT_RANK] {
                low_left += 1;
            }
        }
        for &rank in &spare_pairs.as_slice()[free_pairs..] {
            groups_left += 1;
            strength += i64::from(self.rank_map[rank as usize]);
        }
        (groups_left << HAND_SHIFT) + (low_left << LOW_SINGLE_SHIFT) - strength
    }

    /// Appends the plays this leaf counted, airplanes first, to `groups`.
    pub fn groups(&mut self, counts: &Counts, planes: &[i32], groups: &mut Vec<Pattern>) {
        self.read(counts, planes);
        let mut loose = self.loose_singles(planes);
        let mut spare_pairs = self.loose_pairs(planes);
        for index in 0..planes.len() {
            groups.push(self.plane_group(planes, index));
        }
        let none = [0; ranks::COUNT];
        for &trio in self.trios.as_slice() {
            if !loose.is_empty() {
                groups.push(self.trio(trio, Kind::TrioSingle, loose.get(0), 1));
                loose.remove(0);
            } else if !spare_pairs.is_empty() {
                groups.push(self.trio(trio, Kind::TrioPair, spare_pairs.get(0), 2));
                spare_pairs.remove(0);
            } else {
                groups.push(self.group(Kind::Trio, trio, 1, pattern::TRIO_WIDTH, none));
            }
        }
        for &rank in loose.as_slice() {
            groups.push(self.group(Kind::Single, rank, 1, 1, none));
        }
        for &rank in spare_pairs.as_slice() {
            groups.push(self.group(Kind::Pair, rank, 1, pattern::PAIR_WIDTH, none));
        }
        for &rank in self.bombs.as_slice() {
            let mut width = pattern::MIN_BOMB_WIDTH;
            if self.rules.five_plus_is_bomb {
                width = i32::from(counts[rank as usize]);
            }
            groups.push(self.group(Kind::Bomb, rank, 1, width, none));
        }
        if self.has_rocket {
            let rocket = ranks::SMALL_JOKER as u8;
            groups.push(self.group(Kind::Rocket, rocket, 1, pattern::PAIR_WIDTH, none));
        }
    }

    fn whole_group_strength(&self) -> i64 {
        let map = &self.rank_map;
        let mut strength: i64 = 0;
        for &rank in self.bombs.as_slice().iter().chain(self.trios.as_slice()) {
            strength += i64::from(map[rank as usize]);
        }
        if self.has_rocket {
            strength += i64::from(map[ranks::BIG_JOKER]);
        }
        strength
    }

    fn sort_ranks(&mut self, counts: &Counts) {
        self.singles = RankList::new();
        self.pairs = RankList::new();
        self.trios = RankList::new();
        self.bombs = RankList::new();
        self.has_rocket = counts[ranks::SMALL_JOKER] > 0 && counts[ranks::BIG_JOKER] > 0;
        for (rank, &held) in counts.iter().enumerate() {
            let mut count = i32::from(held);
            if self.has_rocket && rank >= ranks::SMALL_JOKER {
                count -= 1;
            }
            if count >= pattern::MIN_BOMB_WIDTH && self.rules.five_plus_is_bomb {
                self.bombs.push(rank as u8);
                continue;
            }
            while count >= pattern::MIN_BOMB_WIDTH {
                self.bombs.push(rank as u8);
                count -= pattern::MIN_BOMB_WIDTH;
            }
            match count {
                pattern::SINGLE_WIDTH => self.singles.push(rank as u8),
                pattern::PAIR_WIDTH => self.pairs.push(rank as u8),
                pattern::TRIO_WIDTH => self.trios.push(rank as u8),
                _ => {}
            }
        }
    }

    // Tries every wing kind per airplane; few airplanes fit in a hand, so the search is small.
    fn plan_wings(&mut self, planes: &[i32]) {
        self.best_absorbed = -1;
        self.best_low = -1;
        self.best_wings = [Wing::None; MAX_PLANES];
        if !planes.is_empty() {
            self.try_wings(planes, 0, self.singles, self.pairs, 0, 0);
        }
    }

    fn try_wings(
        &mut self,
        planes: &[i32],
        index: usize,
        singles: RankList,
        pairs: RankList,
        absorbed: i32,
        low: i32,
    ) {
        if index == planes.len() {
            if absorbed > self.best_absorbed
                || (absorbed == self.best_absorbed && low > self.best_low)
            {
                self.best_absorbed = absorbed;
                self.best_low = low;
                self.best_wings = self.wings;
            }
            return;
        }
        let length = plane_length(planes, index);
        self.wings[index] = Wing::None;
        self.try_wings(planes, index + 1, singles, pairs, absorbed, low);
        let take = Taken {
            singles,
            pairs,
            absorbed,
            low,
        };
        if self.rules.single_wings_allowed {
            self.try_kind(planes, index, Wing::Singles, length, take);
            if self.rules.single_wings_may_pair && length % pattern::PAIR_WIDTH == 0 {
                let slots = length / pattern::PAIR_WIDTH;
                self.try_kind(planes, index, Wing::PairsInSingleSlots, slots, take);
            }
        }
        if self.rules.pair_wings_allowed {
            self.try_kind(planes, index, Wing::Pairs, length, take);
        }
    }

    fn try_kind(&mut self, planes: &[i32], index: usize, kind: Wing, slots: i32, from: Taken) {
        let from_singles = kind == Wing::Singles;
        let mut pool = if from_singles {
            from.singles
        } else {
            from.pairs
        };
        let taken = self.take_wings(planes, index, &mut pool, slots);
        if (taken.len() as i32) < slots {
            return;
        }
        self.wings[index] = kind;
        let absorbed = from.absorbed + slots;
        if from_singles {
            let low_limit = self.rank_map[LOW_LIMIT_RANK];
            let low_taken = taken
                .as_slice()
                .iter()
                .filter(|&&rank| self.rank_map[rank as usize] < low_limit)
                .count() as i32;
            self.try_wings(
                planes,
                index + 1,
                pool,
                from.pairs,
                absorbed,
                from.low + low_taken,
            );
        } else {
            self.try_wings(planes, index + 1, from.singles, pool, absorbed, from.low);
        }
    }

    // Removes the lowest allowed ranks from the pool. Wings must differ from the airplane's
    // ranks.
    fn take_wings(
        &self,
        planes: &[i32],
        index: usize,
        pool: &mut RankList,
        slots: i32,
    ) -> RankList {
        let start = plane_start(planes, index);
        let length = plane_length(planes, index);
        let mut taken = RankList::new();
        let mut position = 0;
        while position < pool.len() && (taken.len() as i32) < slots {
            let rank = pool.get(position);
            let rank_index = i32::from(rank);
            let in_chain = rank_index >= start && rank_index < start + length;
            let barred = usize::from(rank) >= ranks::TWO && !self.rules.joker_or_two_may_be_wing;
            if in_chain || barred {
                position += 1;
            } else {
                taken.push(rank);
                pool.remove(position);
            }
        }
        taken
    }

    fn loose_singles(&self, planes: &[i32]) -> RankList {
        let mut pool = self.singles;
        for index in 0..planes.len() {
            if self.best_wings[index] == Wing::Singles {
                self.take_wings(planes, index, &mut pool, plane_length(planes, index));
            }
        }
        pool
    }

    fn loose_pairs(&self, planes: &[i32]) -> RankList {
        let mut pool = self.pairs;
        for index in 0..planes.len() {
            let kind = self.best_wings[index];
            if kind != Wing::None && kind != Wing::Singles {
                self.take_wings(planes, index, &mut pool, self.wing_slots(planes, index));
            }
        }
        pool
    }

    fn wing_slots(&self, planes: &[i32], index: usize) -> i32 {
        if self.best_wings[index] == Wing::PairsInSingleSlots {
            return plane_length(planes, index) / pattern::PAIR_WIDTH;
        }
        plane_length(planes, index)
    }

    fn plane_group(&self, planes: &[i32], index: usize) -> Pattern {
        let start = plane_start(planes, index);
        let length = plane_length(planes, index);
        let body = length * pattern::TRIO_WIDTH;
        let kind = self.best_wings[index];
        if kind == Wing::None {
            let none = [0; ranks::COUNT];
            return self.group(Kind::Airplane, start as u8, length, body, none);
        }
        let from_singles = kind == Wing::Singles;
        let mut pool = if from_singles {
            self.singles
        } else {
            self.pairs
        };
        for earlier in 0..index {
            let earlier_kind = self.best_wings[earlier];
            if earlier_kind != Wing::None && (earlier_kind == Wing::Singles) == from_singles {
                self.take_wings(planes, earlier, &mut pool, self.wing_slots(planes, earlier));
            }
        }
        let mut kickers = [0u8; ranks::COUNT];
        let per_rank = if from_singles { 1 } else { 2 };
        let wing_slots = self.wing_slots(planes, index);
        let taken = self.take_wings(planes, index, &mut pool, wing_slots);
        for &rank in taken.as_slice() {
            kickers[rank as usize] += per_rank;
        }
        let cards = body + taken.len() as i32 * i32::from(per_rank);
        let play_kind = if kind == Wing::Pairs {
            Kind::AirplanePairs
        } else {
            Kind::AirplaneSingles
        };
        let effective = i32::from(self.rank_map[start as usize]);
        Pattern::new(play_kind, start, length, cards, kickers, effective)
    }

    fn trio(&self, rank: u8, kind: Kind, kicker: u8, width: i32) -> Pattern {
        let mut kickers = [0u8; ranks::COUNT];
        kickers[kicker as usize] = width as u8;
        let cards = pattern::TRIO_WIDTH + width;
        let effective = i32::from(self.rank_map[rank as usize]);
        Pattern::new(kind, i32::from(rank), 1, cards, kickers, effective)
    }

    fn group(&self, kind: Kind, main: u8, chain: i32, cards: i32, kickers: Counts) -> Pattern {
        let effective = i32::from(self.rank_map[main as usize]);
        Pattern::new(kind, i32::from(main), chain, cards, kickers, effective).read_under(self.rules)
    }
}

/// The wing pools and running totals one airplane's wing choice starts from.
#[derive(Clone, Copy)]
struct Taken {
    singles: RankList,
    pairs: RankList,
    absorbed: i32,
    low: i32,
}

fn plane_start(planes: &[i32], index: usize) -> i32 {
    planes[index] >> PLANE_LENGTH_SHIFT
}

fn plane_length(planes: &[i32], index: usize) -> i32 {
    planes[index] & ((1 << PLANE_LENGTH_SHIFT) - 1)
}
