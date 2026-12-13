//! Decisions part way through a round, built from rollouts the fixtures recorded from a
//! lead, with the moves before them as the round so far. The recorded decisions carry no
//! history, so the tests and benches of dealing by inference start from these.

use crate::deal::{self, Deal};
use crate::decision::Decision;
use crate::fixtures::{self, RecordedDecision, RecordedRoll};
use crate::infer::PastPlay;
use crate::move_generator;
use crate::pattern::{Kind, Pattern};
use crate::ranks::{self, Counts};
use crate::rollout::Rollout;
use crate::table::SEATS;

/// Passes that end a trick.
const PASSES_TO_RESET: i32 = 2;

/// A decision part way through a recorded round.
#[derive(Clone, Debug)]
pub struct Midround {
    /// The decision of the seat to act, its policy's play first among the candidates, then
    /// its other lean plays and a pass when following.
    pub decision: Decision,
    /// What the seat's unseen cards are dealt from. The landlord's kitty is not pinned.
    pub deal: Deal,
    /// The moves so far, from the first lead.
    pub history: Vec<PastPlay>,
    /// The hands every seat holds.
    pub truth: [Counts; SEATS],
}

/// Returns the decision of the seat to act after the first `moves` moves of `roll`, a
/// rollout of `recorded` from a lead, with `seed` as the search seed. Returns `None` when
/// the decision is not a lead, the moves end the round or run past it, the trick on the
/// table holds a bomb, or the seat has fewer than two plays or one that empties its hand,
/// which leaves a ranking nothing to roll out.
pub fn after(
    recorded: &RecordedDecision,
    roll: &RecordedRoll,
    moves: usize,
    seed: i64,
) -> Option<Midround> {
    let start = &recorded.decision;
    if start.current.is_some() || start.table.bombed || moves >= roll.moves.len() {
        return None;
    }
    let mut hands = *recorded.samples.get(roll.sample)?;
    let mut history = Vec::with_capacity(moves);
    let mut trick = Trick::default();
    let mut landlord_played = [0; ranks::COUNT];
    for (index, token) in roll.moves[..moves].iter().enumerate() {
        let seat = (start.seat + index) % SEATS;
        let play = fixtures::read_move(token)?;
        let spent = play.spent_counts();
        for (count, &used) in hands[seat].iter_mut().zip(&spent) {
            *count = count.checked_sub(used)?;
        }
        if seat == start.landlord {
            for (count, &used) in landlord_played.iter_mut().zip(&spent) {
                *count += used;
            }
        }
        trick.step(seat, &play);
        history.push(PastPlay { seat, play });
    }
    if trick.bombed || hands.iter().any(|hand| ranks::total(hand) == 0) {
        return None;
    }
    let seat = (start.seat + moves) % SEATS;
    let mut decision = start.clone();
    decision.seat = seat;
    decision.current = trick.current;
    decision.owner = trick.owner;
    decision.passes = trick.passes;
    decision.candidates = candidates(&decision, &hands);
    let hand_size = ranks::total(&hands[seat]);
    if decision.candidates.len() < 2
        || decision
            .candidates
            .iter()
            .any(|play| play.card_count == hand_size)
    {
        return None;
    }
    let deal = deal_for(&decision, &hands, moves, &landlord_played, seed)?;
    Some(Midround {
        decision,
        deal,
        history,
        truth: hands,
    })
}

// The trick on the table as the moves so far leave it.
struct Trick {
    current: Option<Pattern>,
    owner: i32,
    passes: i32,
    bombed: bool,
}

impl Default for Trick {
    fn default() -> Self {
        Self {
            current: None,
            owner: -1,
            passes: 0,
            bombed: false,
        }
    }
}

impl Trick {
    fn step(&mut self, seat: usize, play: &Pattern) {
        if play.kind == Kind::Pass {
            self.passes += 1;
            if self.passes == PASSES_TO_RESET {
                *self = Self::default();
            }
            return;
        }
        self.current = Some(*play);
        self.owner = seat as i32;
        self.passes = 0;
        self.bombed |= play.kind == Kind::Bomb;
    }
}

// The policy's play, then the seat's other lean plays, then a pass when following.
fn candidates(decision: &Decision, hands: &[Counts; SEATS]) -> Vec<Pattern> {
    let policy = Rollout::new(decision, hands).decide();
    let seat_table = decision.table.seat(decision.seat, false);
    let counts = &hands[decision.seat];
    let mut legal = Vec::new();
    move_generator::generate(
        counts,
        ranks::mask_of(counts),
        decision.current.as_ref(),
        &decision.rules[seat_table.rules],
        &seat_table.standing,
        true,
        &mut legal,
    );
    if decision.current.is_some() {
        legal.push(Pattern::pass());
    }
    let mut found = vec![policy];
    found.extend(legal.into_iter().filter(|play| {
        !(play.same_reading(&policy) && play.spent_counts() == policy.spent_counts())
    }));
    found
}

// The searching seat's own hand, the other seats' hands pooled as unseen, no kitty and none
// exposed.
fn deal_for(
    decision: &Decision,
    hands: &[Counts; SEATS],
    moves: usize,
    landlord_played: &Counts,
    seed: i64,
) -> Option<Deal> {
    let mut values: Vec<i64> = vec![seed, moves as i64];
    values.extend(hands.iter().map(|hand| i64::from(ranks::total(hand))));
    values.extend([0; SEATS]);
    let mut unseen = [0; ranks::COUNT];
    for (other, hand) in hands.iter().enumerate() {
        if other != decision.seat {
            for (count, &held) in unseen.iter_mut().zip(hand) {
                *count += held;
            }
        }
    }
    let none = [0; ranks::COUNT];
    let blocks = [
        hands[decision.seat],
        unseen,
        none,
        *landlord_played,
        none,
        none,
        none,
    ];
    for block in &blocks {
        values.extend(block.iter().map(|&count| i64::from(count)));
    }
    debug_assert_eq!(values.len(), deal::ENCODED_LENGTH);
    Deal::decode(&values, decision.seat, decision.landlord)
}
