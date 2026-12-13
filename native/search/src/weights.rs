//! The numbers from `BotWeights` that a rollout reads.

use crate::pattern::Kind;
use crate::ranks;

/// Scoring and decision weights, read from the game's weights resource.
#[derive(Clone, Debug, PartialEq)]
pub struct Weights {
    /// Most scores one decomposer stores.
    pub memo_cap: usize,
    /// Score taken off a hand per play it still needs.
    pub round_penalty: f64,
    /// Subtracted from a group's top rank to give its value.
    pub rank_offset: f64,
    /// Bonus per play type added to a group's value.
    pub type_bonus: [f64; ranks::COUNT],
    /// Score of a play that empties the hand.
    pub win_value: f64,
    /// Hand size at or under which an opponent is about to go out.
    pub block_cards: i32,
    /// Landlord hand size at or under which peasants open their bombs.
    pub runaway_cards: i32,
    /// Most moves a rollout plays before it gives up.
    pub step_limit: i32,
}

/// Number of values in encoded weights.
pub const ENCODED_LENGTH: usize = 7 + ranks::COUNT;

impl Weights {
    /// Reads weights from `values`: memo cap, round penalty, rank offset, win value, block
    /// cards, runaway cards, step limit, then the type bonus per play type.
    pub fn decode(values: &[f64]) -> Option<Self> {
        if values.len() != ENCODED_LENGTH {
            return None;
        }
        let whole = |value: f64| (value.fract() == 0.0 && value >= 0.0).then_some(value);
        let mut type_bonus = [0.0; ranks::COUNT];
        type_bonus.copy_from_slice(&values[7..]);
        Some(Self {
            memo_cap: whole(values[0])? as usize,
            round_penalty: values[1],
            rank_offset: values[2],
            win_value: values[3],
            block_cards: whole(values[4])? as i32,
            runaway_cards: whole(values[5])? as i32,
            step_limit: whole(values[6])? as i32,
            type_bonus,
        })
    }

    /// Returns the bonus for plays of `kind`.
    pub fn bonus(&self, kind: Kind) -> f64 {
        self.type_bonus[kind as usize]
    }
}
