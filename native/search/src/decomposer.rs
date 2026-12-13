//! Finds the fewest plays that empty a hand, by depth-first search over chains with a memo,
//! as `HandDecomposer` does. A lower score is better: fewer plays, then fewer low singles,
//! then more group strength. Wild cards are a budget: a chain takes one per short rank and
//! the leaf places the rest.

use crate::leaf::Leaf;
use crate::memo::Memo;
use crate::pattern::{self, Kind, Pattern};
use crate::ranks::{self, Counts};
use crate::rules::RuleSet;
use crate::wild_leaf;

/// Bit offset of the rank position in a memo key, above the packed counts.
const POSITION_SHIFT: u32 = 60;
/// Bit offset of the play count in a score.
pub const HAND_SHIFT: u32 = 32;
/// Bit offset of the low-single count in a score.
pub const LOW_SINGLE_SHIFT: u32 = 16;
/// Score above any real one.
const NO_SCORE: i64 = 1 << 56;
/// Bit offset of an airplane's first rank in its packed value, above its length.
pub const PLANE_LENGTH_SHIFT: u32 = 4;
/// Bits one airplane takes in the plane code that distinguishes memos.
const PLANE_CODE_SHIFT: u32 = 8;
/// Bit offset of the untaken wild cards in a memo code.
const BUDGET_SHIFT: u32 = 40;
/// Bit offset of the hand's wild cards by printed rank in a memo code.
const OWN_SHIFT: u32 = 45;
/// Bits one rank takes in the packed count of natural cards a chain took.
const TAKE_BITS: u32 = 2;
const TAKE_MASK: u32 = 3;
const KEY_BITS: u32 = 4;

/// One seat table's decomposer. Its memo is kept across hands, as the rollout shares it.
pub struct HandDecomposer<'a> {
    rules: &'a RuleSet,
    rank_map: Counts,
    last: usize,
    counts: Counts,
    memo: Memo,
    planes: Vec<i32>,
    leaf: Leaf<'a>,
    budget: i32,
    wilds: i32,
    own: Counts,
    own_code: u64,
}

impl<'a> HandDecomposer<'a> {
    /// Returns a decomposer for `rules` and the seat's rank order, storing at most
    /// `memo_cap` scores.
    pub fn new(rules: &'a RuleSet, rank_map: Counts, memo_cap: usize) -> Self {
        Self {
            rules,
            rank_map,
            last: rules.last_chain_rank(),
            counts: [0; ranks::COUNT],
            memo: Memo::new(memo_cap),
            planes: Vec::new(),
            leaf: Leaf::new(rules, rank_map),
            budget: 0,
            wilds: 0,
            own: [0; ranks::COUNT],
            own_code: 0,
        }
    }

    /// Forgets every stored score, as a new decomposer would have none.
    pub fn clear_memo(&mut self) {
        self.memo.clear();
    }

    /// Returns the hand's score, without building its groups.
    pub fn score(&mut self, counts: &Counts) -> i64 {
        self.counts = *counts;
        self.planes.clear();
        self.split_wilds();
        let key = ranks::count_key(&self.counts);
        self.search(0, key, 0)
    }

    /// Replaces `groups` with the hand's best split into plays.
    pub fn decompose(&mut self, counts: &Counts, groups: &mut Vec<Pattern>) {
        groups.clear();
        self.score(counts);
        let key = ranks::count_key(&self.counts);
        self.walk(0, key, 0, groups);
    }

    fn split_wilds(&mut self) {
        self.own = [0; ranks::COUNT];
        self.wilds = 0;
        self.own_code = 0;
        for &rank in self.rules.wild_ranks.as_slice() {
            let rank = rank as usize;
            // A wild rank with no cards still takes its place in the code.
            self.own_code = (self.own_code << KEY_BITS) | u64::from(self.counts[rank]);
            if self.counts[rank] == 0 {
                continue;
            }
            self.own[rank] = self.counts[rank];
            self.wilds += i32::from(self.counts[rank]);
            self.counts[rank] = 0;
        }
        self.budget = self.wilds;
    }

    fn skip_empty(&self, mut position: usize) -> usize {
        while position <= self.last && self.counts[position] == 0 {
            position += 1;
        }
        position
    }

    fn search(&mut self, position: usize, key: u64, plane_code: u64) -> i64 {
        let position = self.skip_empty(position);
        let memo_key = key | ((position as u64) << POSITION_SHIFT);
        let mut memo_code = plane_code;
        if self.wilds > 0 {
            memo_code |= ((self.budget as u64) << BUDGET_SHIFT) | (self.own_code << OWN_SHIFT);
        }
        if let Some(best) = self.memo.get(memo_code, memo_key) {
            return best;
        }
        let best = if position > self.last {
            let counts = self.leaf_counts();
            self.leaf.read(&counts, &self.planes)
        } else {
            let skip = self.search(position + 1, key, plane_code);
            skip.min(self.chains_at(position, key, plane_code))
        };
        self.memo.store(memo_code, memo_key, best);
        best
    }

    fn leaf_counts(&mut self) -> Counts {
        if self.budget == 0 {
            return self.counts;
        }
        let all_spare = self.budget == self.wilds;
        let (counts, planes) = (&self.counts, &self.planes);
        wild_leaf::placed(
            &mut self.leaf,
            &self.own,
            counts,
            planes,
            self.budget,
            all_spare,
        )
    }

    fn minimum_length(&self, width: i32) -> i32 {
        match width {
            pattern::SINGLE_WIDTH => self.rules.min_straight_length,
            pattern::PAIR_WIDTH => self.rules.min_pair_chain_length,
            _ => self.rules.min_airplane_length,
        }
    }

    // True when the chain can extend over `rank`: it holds `width` cards, or one short with
    // a wild card left to take.
    fn extends(&self, rank: usize, width: i32) -> bool {
        let count = i32::from(self.counts[rank]);
        count >= width || (self.budget > 0 && count + 1 == width)
    }

    // Takes the chain's cards at `rank` and returns how many natural cards it took.
    fn take(&mut self, rank: usize, width: i32) -> u32 {
        let take = width.min(i32::from(self.counts[rank]));
        self.counts[rank] -= take as u8;
        self.budget -= width - take;
        take as u32
    }

    fn chains_at(&mut self, start: usize, key: u64, plane_code: u64) -> i64 {
        let mut best = NO_SCORE;
        for width in pattern::SINGLE_WIDTH..=pattern::TRIO_WIDTH {
            let minimum = self.minimum_length(width);
            let mut length: usize = 0;
            let mut chain_key = key;
            let mut takes: u32 = 0;
            let budget = self.budget;
            while start + length <= self.last && self.extends(start + length, width) {
                let take = self.take(start + length, width);
                takes |= take << (length as u32 * TAKE_BITS);
                chain_key =
                    chain_key.wrapping_sub(u64::from(take) << ((start + length) as u32 * KEY_BITS));
                length += 1;
                if length as i32 >= minimum {
                    let score = self.after_chain(start, length, width, chain_key, plane_code);
                    best = best.min(score);
                }
            }
            self.restore(start, length, takes);
            self.budget = budget;
        }
        best
    }

    fn restore(&mut self, start: usize, length: usize, takes: u32) {
        for offset in 0..length {
            self.counts[start + offset] +=
                ((takes >> (offset as u32 * TAKE_BITS)) & TAKE_MASK) as u8;
        }
    }

    fn after_chain(&mut self, start: usize, length: usize, width: i32, key: u64, code: u64) -> i64 {
        let chain = (1i64 << HAND_SHIFT) - i64::from(self.rank_map[start]);
        if width != pattern::TRIO_WIDTH {
            return chain + self.search(start, key, code);
        }
        self.planes
            .push(((start as i32) << PLANE_LENGTH_SHIFT) | length as i32);
        let next_code = self.code_with(code);
        let rest = self.search(start, key, next_code);
        self.planes.pop();
        chain + rest
    }

    fn code_with(&self, plane_code: u64) -> u64 {
        let last_plane = *self.planes.last().expect("an airplane was just added");
        (plane_code << PLANE_CODE_SHIFT) | last_plane as u64
    }

    fn walk(&mut self, position: usize, key: u64, plane_code: u64, groups: &mut Vec<Pattern>) {
        let target = self.search(position, key, plane_code);
        let position = self.skip_empty(position);
        if position > self.last {
            let counts = self.leaf_counts();
            self.leaf.groups(&counts, &self.planes, groups);
        } else if self.search(position + 1, key, plane_code) == target {
            self.walk(position + 1, key, plane_code, groups);
        } else {
            self.walk_chain(position, key, plane_code, target, groups);
        }
    }

    fn walk_chain(
        &mut self,
        start: usize,
        key: u64,
        plane_code: u64,
        target: i64,
        groups: &mut Vec<Pattern>,
    ) {
        for width in pattern::SINGLE_WIDTH..=pattern::TRIO_WIDTH {
            let mut length: usize = 0;
            let mut chain_key = key;
            let mut takes: u32 = 0;
            let budget = self.budget;
            while start + length <= self.last && self.extends(start + length, width) {
                let take = self.take(start + length, width);
                takes |= take << (length as u32 * TAKE_BITS);
                chain_key =
                    chain_key.wrapping_sub(u64::from(take) << ((start + length) as u32 * KEY_BITS));
                length += 1;
                if (length as i32) < self.minimum_length(width) {
                    continue;
                }
                if self.after_chain(start, length, width, chain_key, plane_code) == target {
                    self.keep_chain(start, length, width, chain_key, plane_code, groups);
                    return;
                }
            }
            self.restore(start, length, takes);
            self.budget = budget;
        }
    }

    fn keep_chain(
        &mut self,
        start: usize,
        length: usize,
        width: i32,
        key: u64,
        plane_code: u64,
        groups: &mut Vec<Pattern>,
    ) {
        if width == pattern::TRIO_WIDTH {
            self.planes
                .push(((start as i32) << PLANE_LENGTH_SHIFT) | length as i32);
            let next_code = self.code_with(plane_code);
            self.walk(start, key, next_code, groups);
            return;
        }
        let kind = if width == pattern::PAIR_WIDTH {
            Kind::PairChain
        } else {
            Kind::Straight
        };
        let length = length as i32;
        let effective = i32::from(self.rank_map[start]);
        let none = [0; ranks::COUNT];
        groups.push(Pattern::new(
            kind,
            start as i32,
            length,
            length * width,
            none,
            effective,
        ));
        self.walk(start, key, plane_code, groups);
    }
}
