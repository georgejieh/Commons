//! Deals the unseen cards by what the table has shown. Candidate worlds are dealt as `Deal`
//! deals them; each is weighed by how well it explains the plays so far, and the worlds a
//! search plays are drawn from the candidates by weight.
//!
//! A world is weighed by replaying the round from the first lead on the hands it gives each
//! seat at the start of play (the hand dealt now plus every card the seat has played). At
//! each past decision of a seat other than the searching one, the rollout policy decides
//! from that hand, with the seat's bonus per play kind from `Decision::replay_type_bias` and
//! its lead liking from `Decision::replay_lead_liking`; a
//! decision it makes as the seat did keeps the weight, one where it plays another play
//! multiplies it by `partial`, and one where it passes and the seat played, or the other way
//! round, by `doubt`.
//!
//! `pool` bounds the worlds kept, and so the replays; `cutoff` ends a replay once its weight
//! falls below that share of the best weight found so far for the decision, since a weight
//! only falls as the replay goes on. A candidate dealt twice is replayed once.
//!
//! Cost: one replay a distinct candidate world, about one rollout each, so at most
//! `oversample * wanted` replays a decision, `wanted` being bounded by `pool`. The replay
//! reuses one rollout's buffers and allocates nothing per decision replayed.

use std::collections::HashMap;

use crate::deal::Deal;
use crate::decision::{self, Decision, PATTERN_LENGTH};
use crate::pattern::{Kind, Pattern};
use crate::random::Pcg32;
use crate::ranks::{self, Counts};
use crate::rollout::Rollout;
use crate::table::SEATS;

/// Integers in an encoded past play: the seat, the play, and the counts of the cards spent.
pub const PAST_PLAY_LENGTH: usize = 1 + PATTERN_LENGTH + ranks::COUNT;
/// Values in encoded inference settings.
pub const SETTINGS_LENGTH: usize = 5;
/// Separates the resampling draws from the deals' own.
const RESAMPLE_SALT: u64 = 0x1f3a_9c5d_77e1_b024;

/// How candidate worlds are weighed and drawn.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Inference {
    /// Candidate worlds dealt for each world kept; 0 or 1 turns inference off.
    pub oversample: usize,
    /// Factor, from 0 to 1, for a past decision where the policy passes and the seat played
    /// or the other way round; 1 turns inference off.
    pub doubt: f64,
    /// Factor, from 0 to 1, for a past decision where both play but not the same play.
    pub partial: f64,
    /// Most worlds kept for a decision, and so most deals any play is rolled out on; 0 for no
    /// limit.
    pub pool: usize,
    /// Share, from 0 to 1, of the best weight found so far below which a replay stops; 0
    /// replays every candidate to the end.
    pub cutoff: f64,
}

impl Inference {
    /// Settings under which the deals are the uniform deals.
    pub const OFF: Self = Self {
        oversample: 1,
        doubt: 1.0,
        partial: 1.0,
        pool: 0,
        cutoff: 0.0,
    };

    /// Reads the oversampling, the doubt, the partial factor, the pool and the cutoff.
    /// Returns `None` for an oversampling or a pool that is not a whole number, or a factor
    /// or cutoff outside 0 to 1.
    pub fn decode(values: &[f64]) -> Option<Self> {
        let [oversample, doubt, partial, pool, cutoff] = values else {
            return None;
        };
        let factor = |value: f64| (0.0..=1.0).contains(&value).then_some(value);
        let whole = |value: f64| (value.fract() == 0.0 && value >= 0.0).then_some(value as usize);
        Some(Self {
            oversample: whole(*oversample)?,
            doubt: factor(*doubt)?,
            partial: factor(*partial)?,
            pool: whole(*pool)?,
            cutoff: factor(*cutoff)?,
        })
    }

    /// Returns the worlds kept for a ranking that plays `wanted` deals.
    pub fn kept(&self, wanted: usize) -> usize {
        if self.pool == 0 || self.is_off() {
            wanted
        } else {
            wanted.min(self.pool)
        }
    }

    /// Returns true when the deals are the uniform deals.
    pub fn is_off(&self) -> bool {
        self.oversample <= 1 || (self.doubt >= 1.0 && self.partial >= 1.0)
    }

    // The factor a past decision gives: the policy chose `chosen` where the seat `played`.
    fn factor(&self, chosen: &Pattern, played: &Pattern) -> f64 {
        let chosen_passes = chosen.kind == Kind::Pass;
        let played_passes = played.kind == Kind::Pass;
        if chosen_passes != played_passes {
            return self.doubt;
        }
        let same = chosen_passes
            || (chosen.same_reading(played) && chosen.spent_counts() == played.spent_counts());
        if same { 1.0 } else { self.partial }
    }
}

/// One play or pass of the round so far.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PastPlay {
    /// The seat that played or passed.
    pub seat: usize,
    /// What it played, with the printed cards it spent.
    pub play: Pattern,
}

/// Reads the plays so far, in order, each as `PAST_PLAY_LENGTH` integers: the seat, the play
/// (`decision::decode_pattern`) and the counts of the cards it spent. Returns `None` when a
/// seat is out of range or a play is not by the seat after the one before.
pub fn decode_history(values: &[i64]) -> Option<Vec<PastPlay>> {
    if !values.len().is_multiple_of(PAST_PLAY_LENGTH) {
        return None;
    }
    let mut history: Vec<PastPlay> = Vec::with_capacity(values.len() / PAST_PLAY_LENGTH);
    for entry in values.as_chunks::<PAST_PLAY_LENGTH>().0 {
        let seat = usize::try_from(entry[0])
            .ok()
            .filter(|&seat| seat < SEATS)?;
        if history
            .last()
            .is_some_and(|last| (last.seat + 1) % SEATS != seat)
        {
            return None;
        }
        let mut play = decision::decode_pattern(&entry[1..])?;
        if play.kind == Kind::Pass {
            play = Pattern::pass();
        } else {
            let mut spent = [0; ranks::COUNT];
            for (count, &value) in spent.iter_mut().zip(&entry[1 + PATTERN_LENGTH..]) {
                *count = u8::try_from(value).ok()?;
            }
            play.spent = (spent != play.counts()).then_some(spent);
        }
        history.push(PastPlay { seat, play });
    }
    Some(history)
}

/// The result of weighing one world.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Weighing {
    /// The product of the factors of the past decisions replayed; when the replay stopped
    /// early, at least the world's full weight.
    pub weight: f64,
    /// Past decisions of the other seats the policy was asked about.
    pub decisions: u32,
    /// True when the replay stopped below the floor before the end of the history.
    pub stopped: bool,
}

/// Returns the weight of `world`, the hands as dealt now, for the searching seat `seat`:
/// the product of the factors of every past decision of the other seats. `rollout` is any
/// rollout of the same decision; its buffers are reused, and its seats decide with the
/// bonuses it was started with (`Rollout::for_replay` for the replay table).
pub fn weigh(
    rollout: &mut Rollout,
    world: &[Counts; SEATS],
    history: &[PastPlay],
    seat: usize,
    inference: &Inference,
) -> f64 {
    weigh_until(rollout, world, history, seat, inference, 0.0).weight
}

/// Weighs `world` as `weigh` does, but stops the replay once the weight falls below `floor`,
/// keeping the weight reached so far, or reaches 0.
pub fn weigh_until(
    rollout: &mut Rollout,
    world: &[Counts; SEATS],
    history: &[PastPlay],
    seat: usize,
    inference: &Inference,
    floor: f64,
) -> Weighing {
    let mut weighing = Weighing {
        weight: 1.0,
        decisions: 0,
        stopped: false,
    };
    let Some(first) = history.first() else {
        return weighing;
    };
    let mut start = *world;
    for past in history {
        for (count, &spent) in start[past.seat].iter_mut().zip(&past.play.spent_counts()) {
            *count += spent;
        }
    }
    rollout.restart_at_lead(&start, first.seat);
    for (index, past) in history.iter().enumerate() {
        if past.seat != seat {
            let chosen = rollout.decide();
            weighing.decisions += 1;
            weighing.weight *= inference.factor(&chosen, &past.play);
            if weighing.weight == 0.0 {
                return weighing;
            }
            if weighing.weight < floor {
                weighing.stopped = index + 1 < history.len();
                return weighing;
            }
        }
        rollout.step(&past.play);
    }
    weighing
}

/// The worlds drawn for a ranking and what drawing them cost.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Drawn {
    /// The worlds, in the order the ranking plays them.
    pub worlds: Vec<[Counts; SEATS]>,
    /// Distinct candidate worlds replayed.
    pub replays: u32,
    /// Past decisions the policy was asked about over every replay.
    pub decisions: u32,
    /// Replays stopped below the cutoff.
    pub stopped: u32,
}

/// Returns the worlds for the decision: the first `wanted` deals when inference is off or
/// nothing has been played, else `inference.kept(wanted)` worlds drawn by weight from
/// `oversample` times as many candidate deals and put in an order drawn with the same
/// stream. A candidate dealt before takes the earlier one's weight without a replay. A
/// replay stopped below the cutoff keeps the weight it reached, which is below `cutoff`
/// times the best weight found by then and at least its full weight. Returns `None` when
/// the unseen cards cannot be dealt.
pub fn worlds(
    decision: &Decision,
    deal: &Deal,
    history: &[PastPlay],
    inference: &Inference,
    wanted: usize,
) -> Option<Drawn> {
    if inference.is_off() || history.is_empty() {
        let worlds: Option<Vec<_>> = (0..wanted).map(|sample| deal.deal(sample)).collect();
        return Some(Drawn {
            worlds: worlds?,
            ..Drawn::default()
        });
    }
    let kept = inference.kept(wanted);
    let count = kept * inference.oversample;
    let mut drawn = Drawn::default();
    let mut candidates = Vec::with_capacity(count);
    let mut weights = Vec::with_capacity(count);
    let mut first_seen: HashMap<[Counts; SEATS], usize> = HashMap::with_capacity(count);
    let mut best: f64 = 0.0;
    let mut rollout = Rollout::for_replay(decision, &deal.deal(0)?);
    for sample in 0..count {
        let hands = deal.deal(sample)?;
        let weight = match first_seen.get(&hands) {
            Some(&earlier) => weights[earlier],
            None => {
                let floor = inference.cutoff * best;
                let weighing = weigh_until(
                    &mut rollout,
                    &hands,
                    history,
                    decision.seat,
                    inference,
                    floor,
                );
                drawn.replays += 1;
                drawn.decisions += weighing.decisions;
                drawn.stopped += u32::from(weighing.stopped);
                best = best.max(weighing.weight);
                first_seen.insert(hands, sample);
                weighing.weight
            }
        };
        weights.push(weight);
        candidates.push(hands);
    }
    drawn.worlds = draw(&weights, kept, deal.seed())
        .iter()
        .map(|&index| candidates[index])
        .collect();
    Some(drawn)
}

/// Returns the indexes of `wanted` candidates drawn by `weights` (`resample`) in an order
/// drawn with the same stream, so that copies of one heavy world do not fill the first round
/// of a ranking. `seed` is the deal's seed; the draws are separate from the deals' own.
pub fn draw(weights: &[f64], wanted: usize, seed: u64) -> Vec<usize> {
    let mut stream = Pcg32::seeded(seed ^ RESAMPLE_SALT);
    let mut picked = resample(weights, wanted, &mut stream);
    shuffle(&mut picked, &mut stream);
    picked
}

/// Draws `wanted` indexes of `weights` by systematic resampling: one draw places `wanted`
/// evenly spaced points on the running total, and each index is taken once per point in its
/// stretch. An index is taken the floor or the ceiling of its expected count of times. The
/// indexes come in rising order. With no positive total every index weighs the same.
pub fn resample(weights: &[f64], wanted: usize, stream: &mut Pcg32) -> Vec<usize> {
    let mut picked = Vec::with_capacity(wanted);
    if weights.is_empty() {
        return picked;
    }
    let total: f64 = weights.iter().sum();
    let even = !(total.is_finite() && total > 0.0);
    let weight_of = |index: usize| if even { 1.0 } else { weights[index] };
    let span = if even { weights.len() as f64 } else { total };
    let step = span / wanted as f64;
    let mut point = stream.next_float().min(1.0 - f64::EPSILON) * step;
    let mut index = 0;
    let mut reached = weight_of(0);
    for _ in 0..wanted {
        while point >= reached && index + 1 < weights.len() {
            index += 1;
            reached += weight_of(index);
        }
        picked.push(index);
        point += step;
    }
    picked
}

// Puts `items` in an order drawn from `stream`.
fn shuffle(items: &mut [usize], stream: &mut Pcg32) {
    for last in (1..items.len()).rev() {
        let other = stream.next_int(0, last as i32) as usize;
        items.swap(last, other);
    }
}
