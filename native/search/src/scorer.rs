//! Scores a candidate play by the hand it leaves, as `CandidateScorer` does: the sum of
//! group values minus a penalty per play still needed, plus the seat's bonus for the play's
//! kind.

use crate::decomposer::HandDecomposer;
use crate::pattern::{KIND_COUNT, Pattern};
use crate::ranks::Counts;
use crate::weights::Weights;

/// Scores the plays of one decision with the seat table's shared decomposer.
pub struct Scorer<'d, 'r> {
    /// The deciding seat's hand.
    pub counts: Counts,
    rank_map: Counts,
    weights: &'d Weights,
    type_bias: &'d [f64; KIND_COUNT],
    decomposer: &'d mut HandDecomposer<'r>,
    groups: &'d mut Vec<Pattern>,
}

impl<'d, 'r> Scorer<'d, 'r> {
    /// Returns a scorer for `counts` under the seat's rank order that adds `type_bias`, a
    /// bonus per play kind, to every play it scores. `groups` is scratch space.
    pub fn new(
        counts: Counts,
        rank_map: Counts,
        weights: &'d Weights,
        type_bias: &'d [f64; KIND_COUNT],
        decomposer: &'d mut HandDecomposer<'r>,
        groups: &'d mut Vec<Pattern>,
    ) -> Self {
        Self {
            counts,
            rank_map,
            weights,
            type_bias,
            decomposer,
            groups,
        }
    }

    /// Returns the score of playing `play`, its kind's bonus included.
    pub fn score_play(&mut self, play: &Pattern) -> f64 {
        self.hand_left_value(play) + self.type_bias[play.kind as usize]
    }

    fn hand_left_value(&mut self, play: &Pattern) -> f64 {
        let mut left = self.counts;
        let used = play.spent_counts();
        let mut cards_left = 0;
        for (count, &spent) in left.iter_mut().zip(used.iter()) {
            *count = count.wrapping_sub(spent);
            cards_left += i32::from(*count);
        }
        if cards_left == 0 {
            return self.weights.win_value;
        }
        self.hand_value(&left, 0)
    }

    /// Returns the score of passing: the current hand plus one more round.
    pub fn score_pass(&mut self) -> f64 {
        let counts = self.counts;
        self.hand_value(&counts, 1)
    }

    /// Fills `groups` with the hand's best split into plays.
    pub fn decompose_own_hand(&mut self, groups: &mut Vec<Pattern>) {
        self.decomposer.decompose(&self.counts, groups);
    }

    fn hand_value(&mut self, counts: &Counts, extra_rounds: usize) -> f64 {
        self.decomposer.decompose(counts, self.groups);
        let mut value = 0.0;
        for group in self.groups.iter() {
            value += group_value(group, &self.rank_map, self.weights);
        }
        let rounds = (self.groups.len() + extra_rounds) as f64;
        value - self.weights.round_penalty * rounds
    }
}

// A group is worth its highest card in the seat's rank order. A chain's last card is not
// always the highest: under a reversed order a straight's first card is.
fn group_value(group: &Pattern, rank_map: &Counts, weights: &Weights) -> f64 {
    let main = group.main_rank as usize;
    let mut top = i32::from(rank_map[main]);
    for offset in 1..group.chain_length as usize {
        top = top.max(i32::from(rank_map[main + offset]));
    }
    f64::from(top) - weights.rank_offset + weights.bonus(group.kind)
}
