//! Places a hand's spare wild cards at the decomposer's leaf, as `WildLeaf` does: each card
//! joins the lowest pair while loose singles and pairs outnumber the trios that could carry
//! them, else the lowest single, else the highest trio, else it stays at its own rank.

use crate::leaf::Leaf;
use crate::pattern;
use crate::ranks::{self, Counts};

/// Returns `counts` with `spare` wild cards placed. `own` holds the hand's wild cards by
/// printed rank. While `all_spare`, keeping them all at their own rank is also weighed.
pub fn placed(
    leaf: &mut Leaf,
    own: &Counts,
    counts: &Counts,
    planes: &[i32],
    spare: i32,
    all_spare: bool,
) -> Counts {
    let mut result = *counts;
    let mut left = *own;
    for _ in 0..spare {
        let rank = target(&result, planes.len() as i32).unwrap_or_else(|| next_own(&mut left));
        result[rank] = result[rank].wrapping_add(1);
    }
    if !all_spare {
        return result;
    }
    let mut at_own = *counts;
    for (count, &wild) in at_own.iter_mut().zip(own.iter()) {
        *count = count.wrapping_add(wild);
    }
    if leaf.read(&at_own, planes) < leaf.read(&result, planes) {
        return at_own;
    }
    result
}

fn target(counts: &Counts, planes: i32) -> Option<usize> {
    let mut lowest: [Option<usize>; 4] = [None; 4];
    let mut highest_trio = None;
    let mut by_count = [0i32; 4];
    for (rank, &held) in counts.iter().enumerate().take(ranks::TWO + 1) {
        let count = i32::from(held);
        if (pattern::SINGLE_WIDTH..=pattern::TRIO_WIDTH).contains(&count) {
            let count = count as usize;
            by_count[count] += 1;
            lowest[count].get_or_insert(rank);
            if count == pattern::TRIO_WIDTH as usize {
                highest_trio = Some(rank);
            }
        }
    }
    let single = pattern::SINGLE_WIDTH as usize;
    let pair = pattern::PAIR_WIDTH as usize;
    let loose = by_count[single] + by_count[pair];
    if lowest[pair].is_some() && loose > by_count[pattern::TRIO_WIDTH as usize] + planes {
        return lowest[pair];
    }
    lowest[single].or(highest_trio)
}

fn next_own(own: &mut Counts) -> usize {
    for (rank, count) in own.iter_mut().enumerate().take(ranks::TWO + 1) {
        if *count > 0 {
            *count -= 1;
            return rank;
        }
    }
    ranks::TWO
}
