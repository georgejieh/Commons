//! Lists every legal play for a hand over ranks, in the order `MoveGenerator` lists them.

mod kickers;

use crate::comparator;
use crate::pattern::{self, Kind, Pattern};
use crate::ranks::{self, Counts, RankList};
use crate::rules::RuleSet;
use crate::wild_supply::WildSupply;

/// Number of kickers a four of a kind carries.
const FOUR_TWO_KICKERS: usize = 2;
/// Chain length that asks for chains of every length.
const ANY_LENGTH: i32 = 0;
/// Floor under which no rank is skipped.
const NO_FLOOR: i32 = -1;
/// Both jokers, as a rank mask.
const ROCKET_MASK: i64 = (1 << ranks::SMALL_JOKER) | (1 << ranks::BIG_JOKER);

/// Generation state for one hand: its counts, rules, rank scale and the plays found.
struct Generator<'a> {
    counts: Counts,
    rules: &'a RuleSet,
    rank_map: &'a Counts,
    present: RankList,
    floor: i32,
    supply: Option<WildSupply>,
    moves: &'a mut Vec<Pattern>,
}

/// Fills `moves` with the plays of `counts` that beat `current`, or every lead when
/// `current` is `None`. `rank_map` is the scale keys are read on. `lean` leaves out plays a
/// bot never needs.
pub fn generate(
    counts: &Counts,
    rank_mask: u32,
    current: Option<&Pattern>,
    rules: &RuleSet,
    rank_map: &Counts,
    lean: bool,
    moves: &mut Vec<Pattern>,
) {
    moves.clear();
    let mut generator = Generator::new(counts, rank_mask, rules, rank_map, moves);
    if let Some(supply) = generator.supply.as_mut() {
        supply.lean = lean;
    }
    match current {
        None => generator.lead(),
        Some(current) => generator.follow(current),
    }
}

impl<'a> Generator<'a> {
    fn new(
        counts: &Counts,
        rank_mask: u32,
        rules: &'a RuleSet,
        rank_map: &'a Counts,
        moves: &'a mut Vec<Pattern>,
    ) -> Self {
        let supply = WildSupply::of(counts, rules);
        let mut held = *counts;
        let mut mask = rank_mask;
        if let Some(supply) = supply.as_ref() {
            held = supply.available();
            mask |= ranks::mask_of(&held);
        }
        let mut present = RankList::new();
        for rank in 0..ranks::COUNT {
            if mask & (1 << rank) != 0 {
                present.push(rank as u8);
            }
        }
        Self {
            counts: held,
            rules,
            rank_map,
            present,
            floor: NO_FLOOR,
            supply,
            moves,
        }
    }

    fn lead(&mut self) {
        let rules = self.rules;
        self.rank_groups(Kind::Single, pattern::SINGLE_WIDTH);
        self.rank_groups(Kind::Pair, pattern::PAIR_WIDTH);
        self.rank_groups(Kind::Trio, pattern::TRIO_WIDTH);
        self.trios_with_kicker(Kind::TrioSingle, pattern::SINGLE_WIDTH);
        self.trios_with_kicker(Kind::TrioPair, pattern::PAIR_WIDTH);
        let single = pattern::SINGLE_WIDTH;
        self.chains(
            Kind::Straight,
            single,
            rules.min_straight_length,
            ANY_LENGTH,
        );
        let pair = pattern::PAIR_WIDTH;
        self.chains(
            Kind::PairChain,
            pair,
            rules.min_pair_chain_length,
            ANY_LENGTH,
        );
        let plane = rules.min_airplane_length;
        let trio = pattern::TRIO_WIDTH;
        self.chains(Kind::Airplane, trio, plane, ANY_LENGTH);
        self.chains(Kind::AirplaneSingles, trio, plane, ANY_LENGTH);
        self.chains(Kind::AirplanePairs, trio, plane, ANY_LENGTH);
        self.four_two_singles();
        self.four_two_pairs();
        self.bombs(None);
        self.rocket(None);
    }

    fn follow(&mut self, current: &Pattern) {
        let rules = self.rules;
        self.floor = current.effective_rank();
        let length = current.chain_length;
        match current.kind {
            Kind::Single => self.rank_groups(Kind::Single, pattern::SINGLE_WIDTH),
            Kind::Pair => self.rank_groups(Kind::Pair, pattern::PAIR_WIDTH),
            Kind::Trio => self.rank_groups(Kind::Trio, pattern::TRIO_WIDTH),
            Kind::TrioSingle => self.trios_with_kicker(Kind::TrioSingle, pattern::SINGLE_WIDTH),
            Kind::TrioPair => self.trios_with_kicker(Kind::TrioPair, pattern::PAIR_WIDTH),
            // A chain answers only at a length the follower's own rules allow.
            Kind::Straight => {
                let shortest = length.max(rules.min_straight_length);
                self.chains(current.kind, pattern::SINGLE_WIDTH, shortest, length);
            }
            Kind::PairChain => {
                let shortest = length.max(rules.min_pair_chain_length);
                self.chains(current.kind, pattern::PAIR_WIDTH, shortest, length);
            }
            Kind::Airplane | Kind::AirplaneSingles | Kind::AirplanePairs => {
                let shortest = length.max(rules.min_airplane_length);
                self.chains(current.kind, pattern::TRIO_WIDTH, shortest, length);
            }
            Kind::FourTwoSingles => self.four_two_singles(),
            Kind::FourTwoPairs => self.four_two_pairs(),
            Kind::Pass | Kind::Bomb | Kind::Rocket => {}
        }
        self.floor = NO_FLOOR;
        self.bombs(Some(current));
        self.rocket(Some(current));
    }

    fn maps_above_floor(&self, rank: usize) -> bool {
        i32::from(self.rank_map[rank]) > self.floor
    }

    fn holds(&self, rank: usize, width: i32) -> bool {
        i32::from(self.counts[rank]) >= width
    }

    fn rank_groups(&mut self, kind: Kind, width: i32) {
        let present = self.present;
        for &rank in present.as_slice() {
            let rank = rank as usize;
            if self.holds(rank, width) && self.maps_above_floor(rank) {
                self.add(kind, rank as i32, 1, width, [0; ranks::COUNT]);
            }
        }
    }

    fn trios_with_kicker(&mut self, kind: Kind, width: i32) {
        let present = self.present;
        for &rank in present.as_slice() {
            let rank = rank as usize;
            if !self.holds(rank, pattern::TRIO_WIDTH) || !self.maps_above_floor(rank) {
                continue;
            }
            self.offer_wild_kickers(1 << rank, 1);
            for &kicker in present.as_slice() {
                let kicker = kicker as usize;
                if kicker == rank || !self.holds(kicker, width) || !self.kicker_offered(kicker, 1) {
                    continue;
                }
                if self.own_or_natural(kicker, width) {
                    let mut kickers = [0; ranks::COUNT];
                    kickers[kicker] = width as u8;
                    let cards = pattern::TRIO_WIDTH + width;
                    self.add(kind, rank as i32, 1, cards, kickers);
                }
            }
        }
    }

    fn chains(&mut self, kind: Kind, width: i32, minimum: i32, fixed_length: i32) {
        let last = self.rules.last_chain_rank();
        for start in 0..=last {
            if !self.maps_above_floor(start) {
                continue;
            }
            let mut length: i32 = 0;
            let mut standing = 0;
            while start + (length as usize) <= last && self.holds(start + length as usize, width) {
                if let Some(supply) = self.supply.as_ref() {
                    let natural = i32::from(supply.natural[start + length as usize]);
                    standing += (width - natural).max(0);
                    if standing > supply.total {
                        break;
                    }
                }
                length += 1;
                if length >= minimum && (fixed_length == ANY_LENGTH || length == fixed_length) {
                    self.chain_at(kind, start, length, width);
                }
            }
        }
    }

    fn chain_at(&mut self, kind: Kind, start: usize, length: i32, width: i32) {
        let body = width * length;
        match kind {
            Kind::AirplaneSingles => self.single_wings(start, length, body),
            Kind::AirplanePairs => {
                if self.rules.pair_wings_allowed {
                    let pool = self.wing_pool(start, length, pattern::PAIR_WIDTH);
                    let slots = length as usize;
                    self.kicker_sets(kind, start, length, body, &pool, slots, pattern::PAIR_WIDTH);
                }
            }
            _ => self.add(kind, start as i32, length, body, [0; ranks::COUNT]),
        }
    }

    fn bombs(&mut self, current: Option<&Pattern>) {
        let present = self.present;
        let fewest = pattern::MIN_BOMB_WIDTH;
        for &rank in present.as_slice() {
            let rank = rank as usize;
            let held = i32::from(self.counts[rank]);
            let largest = if self.rules.five_plus_is_bomb {
                held
            } else {
                fewest
            };
            for size in fewest..=largest.min(held) {
                let bomb = self.build(Kind::Bomb, rank, 1, size, [0; ranks::COUNT]);
                self.push_if_beats(bomb, current);
            }
        }
    }

    fn rocket(&mut self, current: Option<&Pattern>) {
        if self.counts[ranks::SMALL_JOKER] == 0 || self.counts[ranks::BIG_JOKER] == 0 {
            return;
        }
        let rocket = self.build(Kind::Rocket, ranks::SMALL_JOKER, 1, 2, [0; ranks::COUNT]);
        self.push_if_beats(rocket, current);
    }

    fn push_if_beats(&mut self, mut play: Pattern, current: Option<&Pattern>) {
        if self.spends(&mut play)
            && current.is_none_or(|current| comparator::beats(&play, current, self.rules))
        {
            self.moves.push(play);
        }
    }

    fn add(&mut self, kind: Kind, main: i32, chain: i32, cards: i32, kickers: Counts) {
        let mut play = self.build(kind, main as usize, chain, cards, kickers);
        if self.spends(&mut play) {
            self.moves.push(play);
        }
    }

    // With wild cards, records the cards the play spends; returns false if the hand cannot
    // spend it.
    fn spends(&self, play: &mut Pattern) -> bool {
        let Some(supply) = self.supply.as_ref() else {
            return true;
        };
        let reading = play.counts();
        let Some(printed) = supply.fill(&reading) else {
            return false;
        };
        if printed != reading {
            play.spent = Some(printed);
        }
        true
    }

    fn build(&self, kind: Kind, main: usize, chain: i32, cards: i32, kickers: Counts) -> Pattern {
        let effective = i32::from(self.rank_map[main]);
        Pattern::new(kind, main as i32, chain, cards, kickers, effective).read_under(self.rules)
    }
}
