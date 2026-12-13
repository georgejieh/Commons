//! Plays one sampled deal to the end on per-rank counts, with the rollout policy at every
//! seat under that seat's own rules and order and with that seat's habits, as `Rollout` does.

use crate::decision::{Decision, LeadLiking, TypeBias};
use crate::decomposer::HandDecomposer;
use crate::move_generator;
use crate::pattern::{Kind, Pattern};
use crate::policy::{self, Habit, Scratch, View};
use crate::ranks::{self, Counts};
use crate::table::{self, SEATS};

/// Passes that end a trick.
const PASSES_TO_RESET: i32 = 2;
/// Value meaning no seat.
const NO_SEAT: i32 = -1;

/// One rollout in progress.
pub struct Rollout<'a> {
    decision: &'a Decision,
    // Each seat's bonus per play kind and lead liking: the decision's rollout tables or its
    // replay tables.
    type_bias: &'a TypeBias,
    lead_liking: &'a LeadLiking,
    hands: [Counts; SEATS],
    turn: usize,
    current: Option<Pattern>,
    owner: i32,
    passes: i32,
    bombed: bool,
    // One decomposer per seat table (seat before a bomb, SEATS + seat after), made when the
    // seat first decides, whose memo lasts the whole rollout.
    decomposers: [Option<HandDecomposer<'a>>; 2 * SEATS],
    legal: Vec<Pattern>,
    scratch: Scratch,
}

impl<'a> Rollout<'a> {
    /// Starts a rollout of `decision` on the dealt `hands`, each seat playing with its bonus
    /// from `Decision::type_bias` and its lead liking from `Decision::lead_liking`.
    pub fn new(decision: &'a Decision, hands: &[Counts; SEATS]) -> Self {
        Self::with_habits(decision, hands, &decision.type_bias, &decision.lead_liking)
    }

    /// Starts a rollout as `new` does for replaying the round so far, each seat playing with
    /// its bonus from `Decision::replay_type_bias` and its lead liking from
    /// `Decision::replay_lead_liking`.
    pub fn for_replay(decision: &'a Decision, hands: &[Counts; SEATS]) -> Self {
        Self::with_habits(
            decision,
            hands,
            &decision.replay_type_bias,
            &decision.replay_lead_liking,
        )
    }

    fn with_habits(
        decision: &'a Decision,
        hands: &[Counts; SEATS],
        type_bias: &'a TypeBias,
        lead_liking: &'a LeadLiking,
    ) -> Self {
        Self {
            decision,
            type_bias,
            lead_liking,
            hands: *hands,
            turn: decision.seat,
            current: decision.current,
            owner: decision.owner,
            passes: decision.passes,
            bombed: decision.table.bombed,
            decomposers: Default::default(),
            legal: Vec::new(),
            scratch: Scratch::default(),
        }
    }

    /// Starts again from the decision's position on the dealt `hands`, as a new rollout
    /// would, but keeps the move buffers and the decomposers' storage. The memos are emptied:
    /// one shared across rollouts fills to its cap and then stores nothing, which makes the
    /// later rollouts several times slower.
    pub fn restart(&mut self, hands: &[Counts; SEATS]) {
        let decision = self.decision;
        for decomposer in self.decomposers.iter_mut().flatten() {
            decomposer.clear_memo();
        }
        self.hands = *hands;
        self.turn = decision.seat;
        self.current = decision.current;
        self.owner = decision.owner;
        self.passes = decision.passes;
        self.bombed = decision.table.bombed;
    }

    /// Starts from the first lead of the round, by `first`, on the hands the seats held when
    /// play began, keeping the buffers and emptying the memos as `restart` does.
    pub fn restart_at_lead(&mut self, hands: &[Counts; SEATS], first: usize) {
        self.restart(hands);
        self.turn = first;
        self.current = None;
        self.owner = NO_SEAT;
        self.passes = 0;
        self.bombed = false;
    }

    /// Returns the seat to act.
    pub fn turn(&self) -> usize {
        self.turn
    }

    /// Applies `play` for the seat to act; a pass passes.
    pub fn step(&mut self, play: &Pattern) {
        if play.kind == Kind::Pass {
            self.passes += 1;
            if self.passes == PASSES_TO_RESET {
                self.current = None;
                self.passes = 0;
                self.bombed = false;
            }
        } else {
            let used = play.spent_counts();
            for (count, &spent) in self.hands[self.turn].iter_mut().zip(used.iter()) {
                *count = count.wrapping_sub(spent);
            }
            self.current = Some(*play);
            self.owner = self.turn as i32;
            self.passes = 0;
            if play.kind == Kind::Bomb && !self.bombed {
                // The round rekeys the play on the table once its trick has a bomb.
                self.bombed = true;
                let standing = self.seat_table(self.turn).standing[play.main_rank as usize];
                self.current = Some(play.rekeyed(i32::from(standing)));
            }
        }
        self.turn = (self.turn + 1) % SEATS;
    }

    /// Plays up to `step_limit` moves and returns the seat that went out, or -1.
    pub fn play_out(&mut self, step_limit: i32) -> i32 {
        self.play_out_with(step_limit, |_| {})
    }

    /// Plays like `play_out`, handing each move to `record` before it is applied.
    pub fn play_out_with(&mut self, step_limit: i32, mut record: impl FnMut(&Pattern)) -> i32 {
        for _ in 0..step_limit {
            let winner = self.finished();
            if winner != NO_SEAT {
                return winner;
            }
            let play = self.decide();
            record(&play);
            self.step(&play);
        }
        self.finished()
    }

    fn finished(&self) -> i32 {
        self.hands
            .iter()
            .position(|hand| ranks::mask_of(hand) == 0)
            .map_or(NO_SEAT, |seat| seat as i32)
    }

    /// Returns the play the rollout policy makes for the seat to act, without applying it.
    pub fn decide(&mut self) -> Pattern {
        let counts = self.hands[self.turn];
        let index = table::index(self.turn, self.bombed);
        let seat_table = self.seat_table(self.turn);
        let rules = &self.decision.rules[seat_table.rules];
        // Generates only the lean moves, as `Bot.considered` would leave them.
        move_generator::generate(
            &counts,
            ranks::mask_of(&counts),
            self.current.as_ref(),
            rules,
            &seat_table.standing,
            true,
            &mut self.legal,
        );
        let mut remaining = [0; SEATS];
        for (size, hand) in remaining.iter_mut().zip(self.hands.iter()) {
            *size = ranks::total(hand);
        }
        let view = View {
            seat: self.turn,
            landlord: self.decision.landlord,
            remaining,
            current: self.current.as_ref(),
            owner: if self.current.is_some() {
                self.owner
            } else {
                NO_SEAT
            },
            own: counts,
        };
        let weights = &self.decision.weights;
        let decomposer = self.decomposers[index].get_or_insert_with(|| {
            HandDecomposer::new(rules, seat_table.rank_map, weights.memo_cap)
        });
        policy::decide(
            &view,
            &mut self.legal,
            seat_table,
            weights,
            Habit {
                type_bias: &self.type_bias[self.turn],
                lead_liking: &self.lead_liking[self.turn],
            },
            decomposer,
            &mut self.scratch,
        )
    }

    fn seat_table(&self, seat: usize) -> &'a table::SeatTable {
        self.decision.table.seat(seat, self.bombed)
    }
}
