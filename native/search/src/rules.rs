//! The legality parameters one seat plays under, as `RuleSet` holds them.

use crate::ranks::{self, RankList};

/// Every rule parameter a rollout reads, frozen at construction.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RuleSet {
    /// Fewest cards in a straight.
    pub min_straight_length: i32,
    /// Fewest pairs in a pair chain.
    pub min_pair_chain_length: i32,
    /// Fewest trios in an airplane.
    pub min_airplane_length: i32,
    /// True when a 2 may be part of a chain.
    pub two_may_chain: bool,
    /// True when a trio or an airplane may carry single cards.
    pub single_wings_allowed: bool,
    /// True when a trio or an airplane may carry pairs.
    pub pair_wings_allowed: bool,
    /// True when a pair may fill two single wings.
    pub single_wings_may_pair: bool,
    /// True when a joker or a 2 may be a wing.
    pub joker_or_two_may_be_wing: bool,
    /// True when both jokers may be kickers.
    pub rocket_may_be_kicker: bool,
    /// True when a four of a kind may carry two singles.
    pub four_two_singles_allowed: bool,
    /// True when a four of a kind may carry two pairs.
    pub four_two_pairs_allowed: bool,
    /// True when the two singles on a four of a kind may share a rank.
    pub four_two_singles_may_share_rank: bool,
    /// True when five or more of a kind is a bomb.
    pub five_plus_is_bomb: bool,
    /// True when the rocket beats a bomb of four wild cards.
    pub rocket_above_wild_bomb: bool,
    /// Wild ranks in the order the rules list them, each from 3 to 2 and listed once.
    pub wild_ranks: RankList,
}

/// Number of integers before the wild ranks in an encoded rule set.
pub const ENCODED_FIELDS: usize = 14;

impl RuleSet {
    /// Reads a rule set from `values`: the fourteen parameters in field order, the number of
    /// wild ranks, then the wild ranks. Returns the rule set and the integers it took.
    pub fn decode(values: &[i64]) -> Option<(Self, usize)> {
        let wild_count = usize::try_from(*values.get(ENCODED_FIELDS)?).ok()?;
        let length = |index: usize| i32::try_from(values[index]).ok();
        let flag = |index: usize| values[index] != 0;
        let used = ENCODED_FIELDS + 1 + wild_count;
        let mut wild_ranks = RankList::new();
        for &rank in values.get(ENCODED_FIELDS + 1..used)? {
            let rank = u8::try_from(rank).ok()?;
            if usize::from(rank) > ranks::TWO || wild_ranks.contains(rank) {
                return None;
            }
            wild_ranks.push(rank);
        }
        let rules = Self {
            min_straight_length: length(0)?,
            min_pair_chain_length: length(1)?,
            min_airplane_length: length(2)?,
            two_may_chain: flag(3),
            single_wings_allowed: flag(4),
            pair_wings_allowed: flag(5),
            single_wings_may_pair: flag(6),
            joker_or_two_may_be_wing: flag(7),
            rocket_may_be_kicker: flag(8),
            four_two_singles_allowed: flag(9),
            four_two_pairs_allowed: flag(10),
            four_two_singles_may_share_rank: flag(11),
            five_plus_is_bomb: flag(12),
            rocket_above_wild_bomb: flag(13),
            wild_ranks,
        };
        Some((rules, used))
    }

    /// Returns true when a card of `rank` may stand in for any rank from 3 to 2.
    pub fn is_wild(&self, rank: i32) -> bool {
        u8::try_from(rank).is_ok_and(|rank| self.wild_ranks.contains(rank))
    }

    /// Returns the highest rank a chain may reach.
    pub fn last_chain_rank(&self) -> usize {
        if self.two_may_chain {
            ranks::TWO
        } else {
            ranks::ACE
        }
    }
}
