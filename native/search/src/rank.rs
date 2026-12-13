//! Ranks every play of a decision by how often the searching seat's side wins after it, by
//! sequential halving: every play is rolled out on the same first deals, the lower half by
//! wins is dropped, and the survivors get twice the deals in the next round, until the plays
//! left are few enough to keep, which share the rest of the budget. One play may be
//! protected: it survives every halving in place of the last survivor.
//!
//! Cost: about `plays * first` rollouts per round, one round per halving, so reaching `keep`
//! plays takes about `plays * first * log2(plays / keep)` rollouts; the budget caps the
//! total. Dealing costs one pass over the ranks per card drawn; dealing by inference adds
//! one replay of the round so far for each candidate world.

use crate::deal::Deal;
use crate::decision::Decision;
use crate::infer::{self, Inference, PastPlay};
use crate::ranks::{self, Counts};
use crate::rollout::Rollout;
use crate::table::SEATS;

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
}

/// Rolls out the decision's candidates as `halving` says and returns each one's tally, in
/// the candidates' order. Ties in a halving keep the earlier candidate. When a candidate
/// empties the hand, it wins without a rollout and nothing is rolled out: every tally is
/// zero. Returns `None` when the unseen cards cannot be dealt.
pub fn rank(decision: &Decision, deal: &Deal, halving: &Halving) -> Option<Vec<Tally>> {
    rank_on(decision, halving, |sample| deal.deal(sample))
}

/// Ranks as `rank` does on worlds drawn by how well they explain `history`, the plays so
/// far (`infer::worlds`), as many as the ranking plays, and returns the tallies with the
/// worlds played in order; none when nothing is rolled out. With inference off the worlds
/// are the uniform deals and the tallies are `rank`'s.
pub fn rank_inferred(
    decision: &Decision,
    deal: &Deal,
    history: &[PastPlay],
    inference: &Inference,
    halving: &Halving,
) -> Option<(Vec<Tally>, Vec<[Counts; SEATS]>)> {
    if is_settled(decision, &deal.deal(0)?) {
        return Some((rank(decision, deal, halving)?, Vec::new()));
    }
    let wanted = deals_needed(decision.candidates.len(), halving);
    let worlds = infer::worlds(decision, deal, history, inference, wanted)?;
    let tallies = rank_on(decision, halving, |sample| worlds.get(sample).copied())?;
    Some((tallies, worlds))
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

// Ranks with `hands_of` giving the hands of each sample in turn.
fn rank_on(
    decision: &Decision,
    halving: &Halving,
    mut hands_of: impl FnMut(usize) -> Option<[Counts; SEATS]>,
) -> Option<Vec<Tally>> {
    let plays = &decision.candidates;
    let mut tallies = vec![Tally::default(); plays.len()];
    let first_hands = hands_of(0)?;
    if is_settled(decision, &first_hands) {
        return Some(tallies);
    }
    let keep = halving.keep.clamp(1, plays.len());
    let mut alive: Vec<usize> = (0..plays.len()).collect();
    let mut rollout = Rollout::new(decision, &first_hands);
    let mut spent = 0;
    let mut next_sample = 0;
    let mut batch = halving.first.max(1);
    loop {
        let left = halving.budget.saturating_sub(spent);
        let deals = round_deals(alive.len(), keep, batch, left, next_sample);
        if deals == 0 {
            break;
        }
        for sample in next_sample..next_sample + deals {
            let hands = hands_of(sample)?;
            for &index in &alive {
                rollout.restart(&hands);
                rollout.step(&plays[index]);
                let winner = rollout.play_out(decision.weights.step_limit);
                tallies[index].deals += 1;
                tallies[index].wins += u32::from(crate::side_won(decision, winner));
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
    Some(tallies)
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
