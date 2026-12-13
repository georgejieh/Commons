//! Ranks every play of a decision by how often the searching seat's side wins after it, by
//! sequential halving: every play is rolled out on the same first deals, the lower half by
//! wins is dropped, and the survivors get twice the deals in the next round, until the plays
//! left are few enough to keep, which share the rest of the budget. One play may be
//! protected: it survives every halving in place of the last survivor.
//!
//! Cost: about `plays * first` rollouts per round, one round per halving, so reaching `keep`
//! plays takes about `plays * first * log2(plays / keep)` rollouts; the budget caps the
//! total. Dealing costs one pass over the ranks per card drawn.

use crate::deal::Deal;
use crate::decision::Decision;
use crate::ranks;
use crate::rollout::Rollout;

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
    let plays = &decision.candidates;
    let mut tallies = vec![Tally::default(); plays.len()];
    let first_hands = deal.deal(0)?;
    let hand_size = ranks::total(&first_hands[decision.seat]);
    if plays.is_empty() || plays.iter().any(|play| play.card_count == hand_size) {
        return Some(tallies);
    }
    let keep = halving.keep.clamp(1, plays.len());
    let mut alive: Vec<usize> = (0..plays.len()).collect();
    let mut rollout = Rollout::new(decision, &first_hands);
    let mut spent = 0;
    let mut next_sample = 0;
    let mut batch = halving.first.max(1);
    loop {
        let left = halving.budget.saturating_sub(spent) / alive.len();
        let mut deals = if alive.len() <= keep {
            left
        } else {
            batch.min(left)
        };
        if next_sample == 0 {
            deals = deals.max(1);
        }
        if deals == 0 {
            break;
        }
        for sample in next_sample..next_sample + deals {
            let hands = deal.deal(sample)?;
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
