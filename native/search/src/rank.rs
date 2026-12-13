//! Ranks every play of a decision by how often the searching seat's side wins after it, by
//! sequential halving: every play is rolled out on the same first deals, the lower half by
//! wins is dropped, and the survivors get twice the deals in the next round, until the plays
//! left are few enough to keep, which share the rest of the budget. One play may be
//! protected: it survives every halving in place of the last survivor.
//!
//! A rollout is decided by its deal and its first play, so a play given a deal it was
//! already rolled out on counts the earlier result again without a rollout. For a peasant,
//! each play's tally also counts the deals on which it leaves room for its side
//! (`room::of`).
//!
//! Cost: about `plays * first` rollouts per round, one round per halving, so reaching `keep`
//! plays takes about `plays * first * log2(plays / keep)` rollouts; the budget caps the
//! total, and repeated deals cost none. Dealing costs one pass over the ranks per card
//! drawn; dealing by inference adds one replay of the round so far for each distinct
//! candidate world. The results of each play on each distinct deal take one byte.

use std::collections::HashMap;

use crate::deal::Deal;
use crate::decision::Decision;
use crate::infer::{self, Inference, PastPlay};
use crate::ranks::{self, Counts};
use crate::rollout::Rollout;
use crate::room;
use crate::table::SEATS;

/// A play's result on a deal not yet rolled out.
const UNKNOWN: u8 = u8::MAX;
/// Result bit: the searching seat's side won.
const WON: u8 = 1;
/// Result bit: the landlord is above the play (`room::Room::landlord_above`).
const LANDLORD_ABOVE: u8 = 2;
/// Result bit: the partner is above the play (`room::Room::partner_above`).
const PARTNER_ABOVE: u8 = 4;

/// How a ranking spends its rollouts.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Halving {
    /// Most rollouts in all, unless the first round alone needs more: every play is rolled
    /// out at least once.
    pub budget: usize,
    /// Deals each play is rolled out on in the first round.
    pub first: usize,
    /// Fewest plays left after a halving; these share what the budget has left.
    pub keep: usize,
    /// The index of a play that is never dropped, such as the seat's own policy play.
    pub protect: Option<usize>,
}

/// One play's results.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Tally {
    /// Deals the play was rolled out on.
    pub deals: u32,
    /// Deals on which the searching seat's side won.
    pub wins: u32,
    /// Deals on which the play leaves room for a peasant's side; 0 for the landlord.
    pub room: u32,
    /// Deals on which the landlord owns the standing play or can beat it without a bomb; 0
    /// for the landlord.
    pub landlord_above: u32,
    /// Deals on which the partner owns the standing play or can beat it without a bomb; 0
    /// for the landlord.
    pub partner_above: u32,
}

impl Tally {
    // Counts one deal from its result bits.
    fn count(&mut self, result: u8) {
        self.deals += 1;
        self.wins += u32::from(result & WON != 0);
        self.landlord_above += u32::from(result & LANDLORD_ABOVE != 0);
        self.partner_above += u32::from(result & PARTNER_ABOVE != 0);
        self.room += u32::from(result & (LANDLORD_ABOVE | PARTNER_ABOVE) == PARTNER_ABOVE);
    }
}

/// What a ranking cost.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Cost {
    /// Candidate worlds replayed to weigh them.
    pub replays: u32,
    /// Past decisions the policy was asked about over those replays.
    pub replayed_decisions: u32,
    /// Replays stopped below the cutoff.
    pub stopped: u32,
    /// Rollouts played; a play given a deal again is not rolled out again.
    pub rollouts: u32,
}

/// A ranking on inferred deals.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Ranking {
    /// Each candidate's tally, in the candidates' order.
    pub tallies: Vec<Tally>,
    /// The worlds played, in order; none when nothing was rolled out.
    pub worlds: Vec<[Counts; SEATS]>,
    /// What the ranking cost.
    pub cost: Cost,
}

/// Rolls out the decision's candidates as `halving` says and returns each one's tally, in
/// the candidates' order. Ties in a halving keep the earlier candidate. When a candidate
/// empties the hand, it wins without a rollout and nothing is rolled out: every tally is
/// zero. Returns `None` when the unseen cards cannot be dealt.
pub fn rank(decision: &Decision, deal: &Deal, halving: &Halving) -> Option<Vec<Tally>> {
    let (tallies, _) = rank_on(decision, halving, usize::MAX, |sample| deal.deal(sample))?;
    Some(tallies)
}

/// Ranks as `rank` does on worlds drawn by how well they explain `history`, the plays so
/// far (`infer::worlds`), as many as the ranking plays or the pool holds, whichever is
/// fewer; no play is given more deals than that. Returns the tallies with the worlds played
/// in order, none when nothing is rolled out, and the cost. With inference off the worlds
/// are the uniform deals and the tallies are `rank`'s.
pub fn rank_inferred(
    decision: &Decision,
    deal: &Deal,
    history: &[PastPlay],
    inference: &Inference,
    halving: &Halving,
) -> Option<Ranking> {
    if is_settled(decision, &deal.deal(0)?) {
        return Some(Ranking {
            tallies: rank(decision, deal, halving)?,
            ..Ranking::default()
        });
    }
    let wanted = deals_needed(decision.candidates.len(), halving);
    let drawn = infer::worlds(decision, deal, history, inference, wanted)?;
    let limit = drawn.worlds.len();
    let (tallies, rollouts) = rank_on(decision, halving, limit, |sample| {
        drawn.worlds.get(sample).copied()
    })?;
    Some(Ranking {
        tallies,
        cost: Cost {
            replays: drawn.replays,
            replayed_decisions: drawn.decisions,
            stopped: drawn.stopped,
            rollouts,
        },
        worlds: drawn.worlds,
    })
}

/// Returns how many deals a ranking of `plays` plays under `halving`, which does not depend
/// on the results.
pub fn deals_needed(plays: usize, halving: &Halving) -> usize {
    if plays == 0 {
        return 0;
    }
    let keep = halving.keep.clamp(1, plays);
    let mut alive = plays;
    let mut spent = 0;
    let mut used = 0;
    let mut batch = halving.first.max(1);
    loop {
        let deals = round_deals(
            alive,
            keep,
            batch,
            halving.budget.saturating_sub(spent),
            used,
        );
        if deals == 0 {
            return used;
        }
        spent += deals * alive;
        used += deals;
        if alive <= keep {
            return used;
        }
        alive = alive.div_ceil(2).max(keep);
        batch *= 2;
    }
}

// Ranks with `hands_of` giving the hands of each sample in turn, on at most `limit` samples,
// and returns the tallies and the rollouts played.
fn rank_on(
    decision: &Decision,
    halving: &Halving,
    limit: usize,
    mut hands_of: impl FnMut(usize) -> Option<[Counts; SEATS]>,
) -> Option<(Vec<Tally>, u32)> {
    let plays = &decision.candidates;
    let mut tallies = vec![Tally::default(); plays.len()];
    let first_hands = hands_of(0)?;
    if is_settled(decision, &first_hands) {
        return Some((tallies, 0));
    }
    let keep = halving.keep.clamp(1, plays.len());
    let mut alive: Vec<usize> = (0..plays.len()).collect();
    let mut rollout = Rollout::new(decision, &first_hands);
    let mut results = Results::new(plays.len());
    let mut spent = 0;
    let mut next_sample = 0;
    let mut batch = halving.first.max(1);
    loop {
        let left = halving.budget.saturating_sub(spent);
        let deals = round_deals(alive.len(), keep, batch, left, next_sample)
            .min(limit.saturating_sub(next_sample));
        if deals == 0 {
            break;
        }
        for sample in next_sample..next_sample + deals {
            let hands = hands_of(sample)?;
            let deal_index = results.index_of(&hands);
            for &index in &alive {
                let result = results.get_or(deal_index, index, || {
                    outcome(decision, &mut rollout, &hands, index)
                });
                tallies[index].count(result);
            }
        }
        spent += deals * alive.len();
        next_sample += deals;
        if alive.len() <= keep {
            break;
        }
        // A stable sort keeps the earlier candidate first among equal wins.
        alive.sort_by(|&a, &b| tallies[b].wins.cmp(&tallies[a].wins));
        alive.truncate(alive.len().div_ceil(2).max(keep));
        if let Some(kept) = halving.protect.filter(|&kept| kept < plays.len())
            && !alive.contains(&kept)
        {
            *alive.last_mut()? = kept;
        }
        alive.sort_unstable();
        batch *= 2;
    }
    Some((tallies, results.rollouts))
}

// Rolls out candidate `index` on `hands` and returns its result bits.
fn outcome(
    decision: &Decision,
    rollout: &mut Rollout,
    hands: &[Counts; SEATS],
    index: usize,
) -> u8 {
    let play = &decision.candidates[index];
    rollout.restart(hands);
    rollout.step(play);
    let winner = rollout.play_out(decision.weights.step_limit);
    let room = room::of(decision, hands, play);
    let mut result = 0;
    if crate::side_won(decision, winner) != 0 {
        result |= WON;
    }
    if room.landlord_above {
        result |= LANDLORD_ABOVE;
    }
    if room.partner_above {
        result |= PARTNER_ABOVE;
    }
    result
}

// Each play's result bits on each distinct deal seen, filled as plays are rolled out.
struct Results {
    plays: usize,
    deals: HashMap<[Counts; SEATS], usize>,
    bits: Vec<u8>,
    rollouts: u32,
}

impl Results {
    fn new(plays: usize) -> Self {
        Self {
            plays,
            deals: HashMap::new(),
            bits: Vec::new(),
            rollouts: 0,
        }
    }

    // The index of `hands` among the distinct deals, a new one when not seen before.
    fn index_of(&mut self, hands: &[Counts; SEATS]) -> usize {
        let next = self.deals.len();
        let index = *self.deals.entry(*hands).or_insert(next);
        if index == next {
            self.bits.resize(self.bits.len() + self.plays, UNKNOWN);
        }
        index
    }

    fn get_or(&mut self, deal: usize, play: usize, roll: impl FnOnce() -> u8) -> u8 {
        let slot = &mut self.bits[deal * self.plays + play];
        if *slot == UNKNOWN {
            *slot = roll();
            self.rollouts += 1;
        }
        *slot
    }
}

// True when there is nothing to roll out: no candidate, or one that empties the hand.
fn is_settled(decision: &Decision, hands: &[Counts; SEATS]) -> bool {
    let hand_size = ranks::total(&hands[decision.seat]);
    let plays = &decision.candidates;
    plays.is_empty() || plays.iter().any(|play| play.card_count == hand_size)
}

// The deals each of `alive` plays gets in a round, from `left` rollouts of the budget: the
// round's batch until `keep` plays are left, then all that is left; at least one in the
// first round, which starts at sample 0.
fn round_deals(alive: usize, keep: usize, batch: usize, left: usize, next_sample: usize) -> usize {
    let share = left / alive;
    let deals = if alive <= keep {
        share
    } else {
        batch.min(share)
    };
    if next_sample == 0 {
        deals.max(1)
    } else {
        deals
    }
}
