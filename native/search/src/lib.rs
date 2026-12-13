//! The rollouts of the Expert villager's search, ported from the game's GDScript so they play
//! the same moves. A rollout plays a sampled deal to the end with the rollout policy at
//! every seat; `roll_many` plays every candidate on every sample of one decision, and
//! `rank::rank` deals its own samples and ranks every play by sequential halving, and
//! `rank::rank_inferred` deals them by how well they explain the plays so far.

pub mod comparator;
pub mod deal;
pub mod decision;
pub mod decomposer;
pub mod fixtures;
pub mod infer;
pub mod leaf;
pub mod memo;
pub mod midround;
pub mod move_generator;
pub mod pattern;
pub mod policy;
pub mod random;
pub mod rank;
pub mod ranks;
pub mod rollout;
pub mod room;
pub mod rules;
pub mod scorer;
pub mod table;
pub mod weights;
pub mod wild_leaf;
pub mod wild_supply;

use decision::Decision;
use pattern::Pattern;
use ranks::Counts;
use rollout::Rollout;
use table::SEATS;

/// Returns 1 if the searching seat's side wins after `candidate` on the deal `hands`, else
/// 0, as `ExpertSearch.roll` does.
pub fn roll(decision: &Decision, hands: &[Counts; SEATS], candidate: &Pattern) -> u8 {
    let mut rollout = Rollout::new(decision, hands);
    rollout.step(candidate);
    let winner = rollout.play_out(decision.weights.step_limit);
    side_won(decision, winner)
}

/// Returns 1 when `winner` is on the searching seat's side, else 0; no winner is a loss.
pub fn side_won(decision: &Decision, winner: i32) -> u8 {
    if winner < 0 {
        return 0;
    }
    let landlord_won = winner as usize == decision.landlord;
    u8::from(landlord_won == (decision.seat == decision.landlord))
}

/// Returns the play the rollout policy makes for the decision's seat on the deal `hands`,
/// with the seat's habits from the decision's rollout tables; a pass only when following.
pub fn policy_play(decision: &Decision, hands: &[Counts; SEATS]) -> Pattern {
    Rollout::new(decision, hands).decide()
}

/// Plays every candidate on every sample and returns the results by sample, then by
/// candidate: 1 for a win of the searching seat's side, 0 otherwise.
pub fn roll_many(decision: &Decision, samples: &[[Counts; SEATS]]) -> Vec<u8> {
    let mut results = Vec::with_capacity(samples.len() * decision.candidates.len());
    for hands in samples {
        for candidate in &decision.candidates {
            results.push(roll(decision, hands, candidate));
        }
    }
    results
}
