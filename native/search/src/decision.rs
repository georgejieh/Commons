//! One searched decision as a rollout needs it, read from integer arrays: the position, the
//! seat tables, the candidates, each seat's bonus per play kind and liking per lead kind, and
//! the sampled deals.

use crate::pattern::{KIND_COUNT, Kind, Pattern};
use crate::ranks::{self, Counts};
use crate::rules::RuleSet;
use crate::table::{SEATS, SeatTable, Table};
use crate::weights::{self, Weights};

/// Integers in an encoded play.
pub const PATTERN_LENGTH: usize = 8;
/// Integers in an encoded position before its candidates.
const POSITION_HEADER: usize = 7 + PATTERN_LENGTH;
/// Integers in an encoded seat table.
const SEAT_TABLE_LENGTH: usize = 1 + 2 * ranks::COUNT;
/// Values in an encoded table of each seat's bonus per play kind.
pub const TYPE_BIAS_LENGTH: usize = SEATS * KIND_COUNT;

/// Each seat's bonus per play kind, seat by seat.
pub type TypeBias = [[f64; KIND_COUNT]; SEATS];
/// Each seat's liking per play kind for its leads, seat by seat (`policy::Habit`).
pub type LeadLiking = [[f64; KIND_COUNT]; SEATS];
const NO_TABLE: TypeBias = [[0.0; KIND_COUNT]; SEATS];

/// Everything the rollouts of one decision start from.
#[derive(Clone, Debug, PartialEq)]
pub struct Decision {
    /// The rule sets the seat tables refer to.
    pub rules: Vec<RuleSet>,
    /// The weights rollouts play by.
    pub weights: Weights,
    /// Each seat's bonus per play kind, added to every play the seat scores in a rollout, as
    /// `BotConfig.type_bias` is; zeros for none.
    pub type_bias: TypeBias,
    /// Each seat's bonus per play kind when the round so far is replayed to weigh a dealt
    /// world (`infer`); zeros for none.
    pub replay_type_bias: TypeBias,
    /// Each seat's liking per play kind for the groups it leads in a rollout; zeros for none.
    pub lead_liking: LeadLiking,
    /// Each seat's liking per play kind for its leads when the round so far is replayed;
    /// zeros for none.
    pub replay_lead_liking: LeadLiking,
    /// The seat tables.
    pub table: Table,
    /// The landlord's seat.
    pub landlord: usize,
    /// The searching seat, which moves first.
    pub seat: usize,
    /// The play on the table, or `None` when the searching seat leads.
    pub current: Option<Pattern>,
    /// The seat whose play is on the table, or -1.
    pub owner: i32,
    /// Passes made since the play on the table.
    pub passes: i32,
    /// The plays the search weighs, the policy's own first.
    pub candidates: Vec<Pattern>,
}

impl Decision {
    /// Reads a decision. `rules` holds the rule-set count, then each rule set
    /// (`RuleSet::decode`). `weights` holds the weights (`Weights::decode`), then no table,
    /// one, two or four, each `TYPE_BIAS_LENGTH` values, seat by seat: with one, each seat's
    /// bonus per play kind for the rollouts and the replay; with two, the bonuses for the
    /// rollouts, then for the replay; with four, those two, then each seat's liking per play
    /// kind for its leads in the rollouts, then in the replay. A table not given is zeros.
    /// `position` holds the landlord, the seat, the trick owner, the
    /// passes, the bomb flag, the number of seat tables (1 or 6), a flag for a play on the
    /// table, that play (`decode_pattern`, zeros when there is none), the candidate count,
    /// the candidates, then each seat table: its rule-set index, rank order and standings.
    pub fn decode(rules: &[i64], weights: &[f64], position: &[i64]) -> Option<Self> {
        let rule_sets = decode_rules(rules)?;
        let (weights, biases) = weights.split_at_checked(weights::ENCODED_LENGTH)?;
        let weights = Weights::decode(weights)?;
        let habits = decode_habits(biases)?;
        let header = position.get(..POSITION_HEADER)?;
        let seat_of = |value: i64| usize::try_from(value).ok().filter(|&seat| seat < SEATS);
        let landlord = seat_of(header[0])?;
        let seat = seat_of(header[1])?;
        let owner = i32::try_from(header[2]).ok()?;
        let passes = i32::try_from(header[3]).ok()?;
        let bombed = header[4] != 0;
        let table_count = usize::try_from(header[5]).ok()?;
        if table_count != 1 && table_count != 2 * SEATS {
            return None;
        }
        let current = if header[6] != 0 {
            Some(decode_pattern(&header[7..])?)
        } else {
            None
        };
        let candidate_count = usize::try_from(*position.get(POSITION_HEADER)?).ok()?;
        let mut offset = POSITION_HEADER + 1;
        let mut candidates = Vec::with_capacity(candidate_count);
        for _ in 0..candidate_count {
            candidates.push(decode_pattern(position.get(offset..)?)?);
            offset += PATTERN_LENGTH;
        }
        let mut seats = Vec::with_capacity(table_count);
        for _ in 0..table_count {
            let values = position.get(offset..offset + SEAT_TABLE_LENGTH)?;
            let rules_index = usize::try_from(values[0])
                .ok()
                .filter(|&index| index < rule_sets.len())?;
            seats.push(SeatTable {
                rules: rules_index,
                rank_map: decode_counts(&values[1..=ranks::COUNT])?,
                standing: decode_counts(&values[1 + ranks::COUNT..])?,
            });
            offset += SEAT_TABLE_LENGTH;
        }
        if offset != position.len() {
            return None;
        }
        Some(Self {
            rules: rule_sets,
            weights,
            type_bias: habits[0],
            replay_type_bias: habits[1],
            lead_liking: habits[2],
            replay_lead_liking: habits[3],
            table: Table { seats, bombed },
            landlord,
            seat,
            current,
            owner,
            passes,
            candidates,
        })
    }
}

fn decode_rules(values: &[i64]) -> Option<Vec<RuleSet>> {
    let count = usize::try_from(*values.first()?).ok()?;
    let mut offset = 1;
    let mut rule_sets = Vec::with_capacity(count);
    for _ in 0..count {
        let (rules, used) = RuleSet::decode(values.get(offset..)?)?;
        rule_sets.push(rules);
        offset += used;
    }
    (offset == values.len() && count > 0).then_some(rule_sets)
}

// Reads no table, one, two or four, and returns the rollout bonuses, the replay bonuses, the
// rollout lead likings and the replay lead likings.
fn decode_habits(values: &[f64]) -> Option<[TypeBias; 4]> {
    let read = |table: &[f64]| {
        let mut rows = NO_TABLE;
        for (row, values) in rows.iter_mut().zip(table.as_chunks::<KIND_COUNT>().0) {
            *row = *values;
        }
        rows
    };
    let (tables, rest) = values.as_chunks::<TYPE_BIAS_LENGTH>();
    if !rest.is_empty() {
        return None;
    }
    match tables {
        [] => Some([NO_TABLE; 4]),
        [both] => Some([read(both), read(both), NO_TABLE, NO_TABLE]),
        [rollouts, replay] => Some([read(rollouts), read(replay), NO_TABLE, NO_TABLE]),
        [rollouts, replay, leads, replay_leads] => Some([
            read(rollouts),
            read(replay),
            read(leads),
            read(replay_leads),
        ]),
        _ => None,
    }
}

fn decode_counts(values: &[i64]) -> Option<Counts> {
    let mut counts = [0; ranks::COUNT];
    for (count, &value) in counts.iter_mut().zip(values) {
        *count = u8::try_from(value).ok()?;
    }
    Some(counts)
}

/// Reads a play from its first `PATTERN_LENGTH` integers: type, main rank, chain length,
/// card count, key, main-wild flag, the kickers' count key, and the spent count key or -1
/// when no wild card stands in.
pub fn decode_pattern(values: &[i64]) -> Option<Pattern> {
    let values = values.get(..PATTERN_LENGTH)?;
    let kind = Kind::from_index(values[0])?;
    let main_rank = i32::try_from(values[1]).ok()?;
    let mut play = Pattern::new(
        kind,
        main_rank,
        i32::try_from(values[2]).ok()?,
        i32::try_from(values[3]).ok()?,
        ranks::counts_of_key(u64::try_from(values[6]).ok()?),
        0,
    );
    play.key = values[4];
    play.main_wild = values[5] != 0;
    if values[7] >= 0 {
        play.spent = Some(ranks::counts_of_key(values[7] as u64));
    }
    Some(play)
}

/// Writes a play as `decode_pattern` reads it.
pub fn encode_pattern(play: &Pattern) -> [i64; PATTERN_LENGTH] {
    [
        play.kind as i64,
        i64::from(play.main_rank),
        i64::from(play.chain_length),
        i64::from(play.card_count),
        play.key,
        i64::from(play.main_wild),
        ranks::count_key(&play.kickers) as i64,
        play.spent
            .map_or(-1, |spent| ranks::count_key(&spent) as i64),
    ]
}

/// Reads sampled deals: each sample is three hands of `ranks::COUNT` counts, seat by seat.
pub fn decode_hands(bytes: &[u8]) -> Option<Vec<[Counts; SEATS]>> {
    let sample_length = SEATS * ranks::COUNT;
    if !bytes.len().is_multiple_of(sample_length) {
        return None;
    }
    let samples = bytes
        .chunks_exact(sample_length)
        .map(|sample| {
            let mut hands = [[0; ranks::COUNT]; SEATS];
            for (hand, counts) in hands
                .iter_mut()
                .zip(sample.as_chunks::<{ ranks::COUNT }>().0)
            {
                *hand = *counts;
            }
            hands
        })
        .collect();
    Some(samples)
}
