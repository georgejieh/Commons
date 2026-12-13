//! Deals the cards the searching seat has not seen to the other seats, as
//! `ExpertSearch.deal_unseen` does: exposed hands as shown, the landlord's unplayed kitty to
//! the landlord, and the rest drawn with the engine's generator under the same seed for each
//! sample.

use crate::random::Pcg32;
use crate::ranks::{self, Counts};
use crate::table::SEATS;

/// `RandomStreams.FNV_PRIME`, which spreads the sample number over the seed.
const FNV_PRIME: u64 = 1_099_511_628_211;
/// Bit offset of the history length in a sample seed.
const HISTORY_SHIFT: u32 = 8;
/// Integers before the per-rank counts: the search seed, the history length, the hand sizes
/// and the exposed flags.
const HEADER: usize = 2 + 2 * SEATS;
/// Integers in an encoded deal.
pub const ENCODED_LENGTH: usize = HEADER + (4 + SEATS) * ranks::COUNT;

/// What the unseen cards of one decision are dealt from. Every sample starts from the same
/// known hands and pool; only the draws differ.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Deal {
    seat: usize,
    seed: u64,
    sizes: [i32; SEATS],
    known: [Counts; SEATS],
    pool: Counts,
}

impl Deal {
    /// Reads a deal for the searching `seat` with the landlord at `landlord`. `values` holds
    /// the search seed, the length of the play history, each seat's hand size, a flag per
    /// seat for an exposed hand, then per-rank counts: the seat's own hand, the unseen cards,
    /// the kitty, every card the landlord has played, and each seat's exposed hand (zeros
    /// when not exposed).
    pub fn decode(values: &[i64], seat: usize, landlord: usize) -> Option<Self> {
        if values.len() != ENCODED_LENGTH || seat >= SEATS || landlord >= SEATS {
            return None;
        }
        let counts = |block: usize| counts_at(values, HEADER + block * ranks::COUNT);
        let own = counts(0)?;
        let history = u64::try_from(values[1]).ok()?;
        let mut sizes = [0; SEATS];
        for (size, &value) in sizes.iter_mut().zip(&values[2..2 + SEATS]) {
            *size = i32::try_from(value).ok()?;
        }
        let exposed = &values[2 + SEATS..HEADER];
        let mut pool = counts(1)?;
        let mut known = [[0; ranks::COUNT]; SEATS];
        known[seat] = own;
        for shown in (0..SEATS).filter(|&shown| exposed[shown] != 0) {
            known[shown] = counts(4 + shown)?;
            take(&mut pool, &known[shown]);
        }
        if seat != landlord && exposed[landlord] == 0 {
            let played = counts(3)?;
            let mut kept = counts(2)?;
            for (count, &spent) in kept.iter_mut().zip(played.iter()) {
                *count = count.saturating_sub(spent);
            }
            for rank in 0..ranks::COUNT {
                let moved = kept[rank].min(pool[rank]);
                pool[rank] -= moved;
                known[landlord][rank] += moved;
            }
        }
        Some(Self {
            seat,
            seed: (values[0] as u64) ^ ranks::count_key(&own) ^ (history << HISTORY_SHIFT),
            sizes,
            known,
            pool,
        })
    }

    /// Returns the seed the samples are drawn under, for draws that must follow them.
    pub fn seed(&self) -> u64 {
        self.seed
    }

    /// Returns the hands of sample `sample`, seat by seat, or `None` when the hand sizes
    /// cannot be met from the pool.
    pub fn deal(&self, sample: usize) -> Option<[Counts; SEATS]> {
        let mut hands = self.known;
        let mut pool = self.pool;
        let mut pool_size = ranks::total(&pool);
        let seed = self.seed ^ (sample as u64).wrapping_mul(FNV_PRIME);
        let mut stream = Pcg32::seeded(seed);
        for (seat, hand) in hands.iter_mut().enumerate() {
            if seat == self.seat {
                continue;
            }
            let needed = self.sizes[seat] - ranks::total(hand);
            if needed < 0 || needed > pool_size {
                return None;
            }
            for _ in 0..needed {
                let rank = nth_card(&pool, stream.next_int(0, pool_size - 1));
                hand[rank] += 1;
                pool[rank] -= 1;
                pool_size -= 1;
            }
        }
        Some(hands)
    }
}

// The pool is a list of ranks in rising order, so the card at `index` is found by counts.
fn nth_card(pool: &Counts, index: i32) -> usize {
    let mut left = index;
    for (rank, &count) in pool.iter().enumerate() {
        left -= i32::from(count);
        if left < 0 {
            return rank;
        }
    }
    ranks::COUNT - 1
}

fn take(pool: &mut Counts, cards: &Counts) {
    for (count, &taken) in pool.iter_mut().zip(cards.iter()) {
        *count -= (*count).min(taken);
    }
}

fn counts_at(values: &[i64], offset: usize) -> Option<Counts> {
    let mut counts = [0; ranks::COUNT];
    for (count, &value) in counts
        .iter_mut()
        .zip(values.get(offset..offset + ranks::COUNT)?)
    {
        *count = u8::try_from(value).ok()?;
    }
    Some(counts)
}
