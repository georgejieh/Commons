//! Whether a peasant's play leaves room for its side on one deal: the landlord holds no play
//! that beats the standing play without a bomb or the rocket, and the partner owns the
//! standing play or holds one that beats it the same way. The standing play is the play
//! itself, or for a pass the play on the table and its owner.
//!
//! The test reads counts, not plays: one pass over the ranks for each shape, without
//! listing the hand's plays. It answers as lean move generation would for a seat playing
//! by its own rules and rank order. With wild ranks, a wild card stands in for any rank from
//! 3 to 2 in the body of a play that holds a card of its own rank, a chain's stand-ins
//! together no more than the wild cards held, as move generation allows; a kicker and the
//! four of a four with two are made of the cards' own ranks, as lean generation requires.
//! A kicker is not checked against the wild cards the body takes, so the test can find an
//! answer that a hand short of wild cards does not have.

use crate::decision::Decision;
use crate::pattern::{self, Kind, Pattern};
use crate::ranks::{self, Counts};
use crate::rules::RuleSet;
use crate::table::SEATS;
use crate::wild_supply::WildSupply;

/// Kickers a four of a kind carries.
const FOUR_TWO_KICKERS: usize = 2;

/// What a play leaves on one deal.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Room {
    /// The landlord owns the standing play or holds a play that beats it without a bomb.
    pub landlord_above: bool,
    /// The partner owns the standing play or holds a play that beats it without a bomb.
    pub partner_above: bool,
}

impl Room {
    /// Returns true when the landlord cannot answer and the partner can, or owns the trick.
    pub fn has_room(&self) -> bool {
        !self.landlord_above && self.partner_above
    }
}

/// Returns what `candidate` leaves the searching seat's side on the deal `hands`. Every part
/// is false for the landlord's own decision.
pub fn of(decision: &Decision, hands: &[Counts; SEATS], candidate: &Pattern) -> Room {
    let seat = decision.seat;
    let landlord = decision.landlord;
    if seat == landlord {
        return Room::default();
    }
    let partner = (0..SEATS)
        .find(|&other| other != seat && other != landlord)
        .unwrap_or(seat);
    let (standing, owner) = if candidate.kind == Kind::Pass {
        match decision.current {
            Some(current) => (current, decision.owner),
            None => return Room::default(),
        }
    } else {
        (*candidate, seat as i32)
    };
    let above = |other: usize| {
        if owner == other as i32 {
            return true;
        }
        let table = decision.table.seat(other, decision.table.bombed);
        let rules = &decision.rules[table.rules];
        beats_without_bomb(&hands[other], &standing, rules, &table.standing)
    };
    Room {
        landlord_above: above(landlord),
        partner_above: above(partner),
    }
}

/// Returns true when `counts` hold a play other than a bomb or the rocket that beats `play`
/// for a seat playing by `rules`, its keys read on `standing`.
pub fn beats_without_bomb(
    counts: &Counts,
    play: &Pattern,
    rules: &RuleSet,
    standing: &Counts,
) -> bool {
    if play.kind == Kind::Pass || play.is_bomb() {
        return false;
    }
    let hand = Hand::new(counts, rules, standing, play.effective_rank());
    let length = play.chain_length;
    let trio = pattern::TRIO_WIDTH;
    match play.kind {
        Kind::Single => hand.group_above(pattern::SINGLE_WIDTH),
        Kind::Pair => hand.group_above(pattern::PAIR_WIDTH),
        Kind::Trio => hand.group_above(trio),
        Kind::TrioSingle => hand.trio_with_kicker(pattern::SINGLE_WIDTH),
        Kind::TrioPair => hand.trio_with_kicker(pattern::PAIR_WIDTH),
        Kind::Straight => {
            length >= rules.min_straight_length && hand.chain(pattern::SINGLE_WIDTH, length, 0)
        }
        Kind::PairChain => {
            length >= rules.min_pair_chain_length && hand.chain(pattern::PAIR_WIDTH, length, 0)
        }
        Kind::Airplane => length >= rules.min_airplane_length && hand.chain(trio, length, 0),
        Kind::AirplaneSingles => {
            length >= rules.min_airplane_length
                && rules.single_wings_allowed
                && hand.chain(trio, length, pattern::SINGLE_WIDTH)
        }
        Kind::AirplanePairs => {
            length >= rules.min_airplane_length
                && rules.pair_wings_allowed
                && hand.chain(trio, length, pattern::PAIR_WIDTH)
        }
        Kind::FourTwoSingles => rules.four_two_singles_allowed && hand.four_two(false),
        Kind::FourTwoPairs => rules.four_two_pairs_allowed && hand.four_two(true),
        Kind::Pass | Kind::Bomb | Kind::Rocket => false,
    }
}

// One answering hand and the rank its play must stand above.
struct Hand<'a> {
    counts: &'a Counts,
    rules: &'a RuleSet,
    standing: &'a Counts,
    floor: i32,
    // Cards that can read as each rank in a body: the rank's own, plus every wild card for
    // ranks 3 to 2.
    reach: Counts,
    // For each rank, the cards that do not stand in for another: all of them without wild
    // cards, none of a wild rank otherwise.
    natural: Counts,
    wild_total: i32,
}

impl<'a> Hand<'a> {
    fn new(counts: &'a Counts, rules: &'a RuleSet, standing: &'a Counts, floor: i32) -> Self {
        let (reach, natural, wild_total) = match WildSupply::of(counts, rules) {
            Some(supply) => (supply.available(), supply.natural, supply.total),
            None => (*counts, *counts, 0),
        };
        Self {
            counts,
            rules,
            standing,
            floor,
            reach,
            natural,
            wild_total,
        }
    }

    fn above_floor(&self, rank: usize) -> bool {
        i32::from(self.standing[rank]) > self.floor
    }

    // A body of `width` at `rank` from cards that can read as it. A play must spend a card
    // as its own rank, so without a kicker the body needs one of the rank's own cards.
    fn body_at(&self, rank: usize, width: i32, kicked: bool) -> bool {
        (kicked || self.counts[rank] > 0) && i32::from(self.reach[rank]) >= width
    }

    fn group_above(&self, width: i32) -> bool {
        (0..ranks::COUNT).any(|rank| self.above_floor(rank) && self.body_at(rank, width, false))
    }

    // Ranks outside `body` (a rank mask) whose own cards fill a kicker of `width`, and
    // whether both jokers are among them.
    fn kicker_ranks(&self, body: u32, width: i32, wings: bool) -> (usize, bool) {
        let mut found = 0;
        let mut jokers = 0;
        for rank in 0..ranks::COUNT {
            let excluded = body & (1 << rank) != 0
                || (wings && rank >= ranks::TWO && !self.rules.joker_or_two_may_be_wing);
            if excluded || i32::from(self.counts[rank]) < width {
                continue;
            }
            found += 1;
            if rank >= ranks::SMALL_JOKER {
                jokers += 1;
            }
        }
        (found, jokers == 2)
    }

    // True when `slots` single kickers can be picked, one a rank, from `found` ranks of
    // which both jokers may be two, the rocket being refused as a kicker unless the rules
    // allow it.
    fn singles_fit(&self, found: usize, rocket: bool, slots: usize) -> bool {
        let usable = if rocket && !self.rules.rocket_may_be_kicker {
            found - 1
        } else {
            found
        };
        usable >= slots
    }

    fn trio_with_kicker(&self, width: i32) -> bool {
        (0..ranks::COUNT).any(|rank| {
            self.above_floor(rank)
                && self.body_at(rank, pattern::TRIO_WIDTH, true)
                && self.kicker_ranks(1 << rank, width, false).0 >= 1
        })
    }

    // A chain of `length` ranks of `width` above the floor, with `length` wings of
    // `wing_width` when it is not 0.
    fn chain(&self, width: i32, length: i32, wing_width: i32) -> bool {
        let last = self.rules.last_chain_rank() as i32;
        (0..=last - length + 1).any(|start| {
            let start = start as usize;
            let end = start + length as usize;
            self.above_floor(start)
                && self.chain_body(start, end, width, wing_width != 0)
                && (wing_width == 0 || self.wings(start, end, length as usize, wing_width))
        })
    }

    fn chain_body(&self, start: usize, end: usize, width: i32, kicked: bool) -> bool {
        let mut stand_ins = 0;
        let mut own = 0;
        for rank in start..end {
            if i32::from(self.reach[rank]) < width {
                return false;
            }
            stand_ins += (width - i32::from(self.natural[rank])).max(0);
            own += self.counts[rank];
        }
        (kicked || own > 0) && stand_ins <= self.wild_total
    }

    fn wings(&self, start: usize, end: usize, slots: usize, width: i32) -> bool {
        let body = ((1u32 << (end - start)) - 1) << start;
        let (found, rocket) = self.kicker_ranks(body, width, true);
        if width == pattern::PAIR_WIDTH {
            return found >= slots;
        }
        if self.singles_fit(found, rocket, slots) {
            return true;
        }
        let pair_slots = slots / pattern::PAIR_WIDTH as usize;
        self.rules.single_wings_may_pair
            && slots.is_multiple_of(pattern::PAIR_WIDTH as usize)
            && self.kicker_ranks(body, pattern::PAIR_WIDTH, true).0 >= pair_slots
    }

    fn four_two(&self, pairs: bool) -> bool {
        let four = pattern::MIN_BOMB_WIDTH;
        (0..ranks::COUNT).any(|rank| {
            if !self.above_floor(rank) || i32::from(self.counts[rank]) < four {
                return false;
            }
            if pairs {
                return self.kicker_ranks(1 << rank, pattern::PAIR_WIDTH, false).0
                    >= FOUR_TWO_KICKERS;
            }
            let (found, rocket) = self.kicker_ranks(1 << rank, pattern::SINGLE_WIDTH, false);
            self.singles_fit(found, rocket, FOUR_TWO_KICKERS)
                || (self.rules.four_two_singles_may_share_rank
                    && self.kicker_ranks(1 << rank, pattern::PAIR_WIDTH, false).0 >= 1)
        })
    }
}
