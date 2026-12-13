//! The play every seat makes inside a rollout: `Bot.decide_play` for the config rollouts play
//! by (`BotConfig.rollout_config`), a Medium bot with a new config's traits and the seat's
//! bonus per play kind as its `type_bias`. Medium does not read the table, so the Hard
//! branches of the lead and follow policies never run here, and a new config neither slacks
//! nor plays greedily.
//!
//! A seat may also have a lead habit, which no GDScript bot has: a liking per play kind. When
//! it leads and neither going out, a forced win nor feeding a teammate decides the lead, it
//! leads the weakest of the groups of its hand whose kind it likes best, if that liking is
//! above zero; otherwise it leads as Medium does. The groups are those the weakest-group rule
//! weighs: the hand's best split into plays, controls left out, so a habit never breaks a
//! group up and never leads a 2, a joker or a bomb early. A group's kind is the kind of the
//! play it is led as: a trio or airplane the split gave kickers is a trio with a single or a
//! pair, or an airplane with wings, unless a kicker is a 2 or a joker, in which case the group
//! is led bare and is a trio or an airplane. With every liking at zero or below the policy
//! plays exactly as Medium does.

use crate::decomposer::HandDecomposer;
use crate::pattern::{KIND_COUNT, Kind, Pattern};
use crate::random::{self, Pcg32};
use crate::ranks::{self, Counts};
use crate::scorer::Scorer;
use crate::table::{SEATS, SeatTable};
use crate::weights::Weights;
use crate::wild_supply;

/// Card count above any real hand.
const NO_CARDS: i32 = 99;
/// Hand size of a teammate close to going out.
const TWO_CARDS: i32 = 2;
/// Rank below which a card counts as low and is led first.
const LOW_LIMIT_RANK: usize = ranks::TEN;
/// Value meaning no seat.
const NO_SEAT: i32 = -1;

// The traits of a new `BotConfig`, which rollouts play by.
const COOPERATION: f64 = 1.0;
const LOYALTY: f64 = 0.0;
const MAX_COOPERATION: f64 = 1.0;
const GRUDGE: f64 = 0.0;
const MEMORY: f64 = 0.0;
const BOMB_SHIFT: f64 = 0.0;
const SEARCH_SEED: u64 = 0;
// Bits the history size is shifted by in a decision's roll seed.
const HISTORY_SHIFT: u32 = 8;

/// What a seat sees at one decision inside a rollout.
pub struct View<'a> {
    /// The deciding seat.
    pub seat: usize,
    /// The landlord's seat.
    pub landlord: usize,
    /// Cards left per seat.
    pub remaining: [i32; SEATS],
    /// The play to beat, or `None` when leading.
    pub current: Option<&'a Pattern>,
    /// The seat whose play is on the table, or -1 when leading.
    pub owner: i32,
    /// The deciding seat's hand.
    pub own: Counts,
}

/// Scratch space a decision fills, kept by the caller so nothing is allocated per move.
#[derive(Default)]
pub struct Scratch {
    groups: Vec<Pattern>,
    scored: Vec<Pattern>,
    kept: Vec<Pattern>,
}

/// The deciding seat's habits.
#[derive(Clone, Copy)]
pub struct Habit<'a> {
    /// Added to the score of every play of its kind, as `BotConfig.type_bias` is.
    pub type_bias: &'a [f64; KIND_COUNT],
    /// Liking per play kind for the group the seat leads; zero or below for none.
    pub lead_liking: &'a [f64; KIND_COUNT],
}

/// Returns the play for `legal` (from lean generation); a pass only when following.
pub fn decide(
    view: &View,
    legal: &mut Vec<Pattern>,
    table: &SeatTable,
    weights: &Weights,
    habit: Habit,
    decomposer: &mut HandDecomposer,
    scratch: &mut Scratch,
) -> Pattern {
    keep_considered(legal);
    if legal.is_empty() {
        return Pattern::pass();
    }
    let Scratch {
        groups,
        scored,
        kept,
    } = scratch;
    let scorer = Scorer::new(
        view.own,
        table.rank_map,
        weights,
        habit.type_bias,
        decomposer,
        scored,
    );
    let mut position = Position::new(view, table, weights, scorer, groups, habit.lead_liking);
    if view.current.is_none() {
        position.lead(legal)
    } else {
        position.follow(legal, kept)
    }
}

// Keeps only lean plays (`Bot.considered`), unless all or none of them are.
fn keep_considered(legal: &mut Vec<Pattern>) {
    let lean = legal
        .iter()
        .filter(|play| wild_supply::is_lean(play))
        .count();
    if lean != legal.len() && lean != 0 {
        legal.retain(wild_supply::is_lean);
    }
}

/// What the deciding seat knows at one decision (`BotPosition` for a Medium bot).
struct Position<'v, 'd, 'r> {
    view: &'v View<'v>,
    rank_map: Counts,
    weights: &'d Weights,
    scorer: Scorer<'d, 'r>,
    teammate: i32,
    opponent_cards: i32,
    teammate_cards: i32,
    groups: &'d Vec<Pattern>,
    controls: u64,
    effective_hands: i32,
    lead_liking: &'d [f64; KIND_COUNT],
}

impl<'v, 'd, 'r> Position<'v, 'd, 'r> {
    fn new(
        view: &'v View<'v>,
        table: &SeatTable,
        weights: &'d Weights,
        mut scorer: Scorer<'d, 'r>,
        groups: &'d mut Vec<Pattern>,
        lead_liking: &'d [f64; KIND_COUNT],
    ) -> Self {
        let teammate = teammate_of(view.seat, view.landlord);
        let mut opponent_cards = NO_CARDS;
        let mut teammate_cards = NO_CARDS;
        for other in 0..SEATS {
            if other as i32 == teammate && other != view.seat {
                teammate_cards = view.remaining[other];
            } else if other != view.seat {
                opponent_cards = opponent_cards.min(view.remaining[other]);
            }
        }
        scorer.decompose_own_hand(groups);
        // Without counting cards, only 2s, jokers and bombs are controls.
        let mut controls: u64 = 0;
        for (index, group) in groups.iter().enumerate() {
            let is_high = usize::from(table.rank_map[group.main_rank as usize]) >= ranks::TWO;
            if is_high || group.kind == Kind::Bomb {
                controls |= 1 << index;
            }
        }
        let effective_hands = groups.len() as i32 - controls.count_ones() as i32;
        Self {
            view,
            rank_map: table.rank_map,
            weights,
            scorer,
            teammate,
            opponent_cards,
            teammate_cards,
            groups,
            controls,
            effective_hands,
            lead_liking,
        }
    }

    fn is_control(&self, index: usize) -> bool {
        self.controls & (1 << index) != 0
    }

    fn rank_of(&self, rank: i32) -> i32 {
        i32::from(self.rank_map[rank as usize])
    }

    fn is_landlord(&self) -> bool {
        self.view.seat == self.view.landlord
    }

    fn forced_win(&self) -> bool {
        self.effective_hands <= 1
    }

    fn going_out(&self, legal: &[Pattern]) -> Option<Pattern> {
        let size = self.view.remaining[self.view.seat];
        legal.iter().find(|play| play.card_count == size).copied()
    }

    fn is_lower(&self, play: &Pattern, other: Option<&Pattern>) -> bool {
        other.is_none_or(|other| self.rank_of(play.main_rank) < self.rank_of(other.main_rank))
    }

    // `LeadPolicy.choose` with no card counting.
    fn lead(&mut self, legal: &[Pattern]) -> Pattern {
        if let Some(play) = self.going_out(legal) {
            return play;
        }
        if self.forced_win() {
            let forced = (0..self.groups.len())
                .filter(|&index| self.is_control(index))
                .find_map(|index| self.usable(&self.groups[index], legal));
            if let Some(play) = forced {
                return play;
            }
        }
        if self.teammate_cards <= TWO_CARDS
            && let Some(play) = self.feed_teammate(legal)
        {
            return play;
        }
        if let Some(play) = self.liked_group(legal) {
            return play;
        }
        if let Some(play) = self.weakest_group(legal, |_| true) {
            return play;
        }
        self.best_scored(legal)
    }

    // The weakest of the groups whose kind the seat likes best, when it likes one it holds.
    fn liked_group(&self, moves: &[Pattern]) -> Option<Pattern> {
        if self.lead_liking.iter().all(|&liking| liking <= 0.0) {
            return None;
        }
        let mut best_liking = 0.0;
        for (index, group) in self.groups.iter().enumerate() {
            if self.is_control(index) {
                continue;
            }
            if let Some(play) = self.usable(group, moves) {
                best_liking = f64::max(best_liking, self.lead_liking[play.kind as usize]);
            }
        }
        if best_liking <= 0.0 {
            return None;
        }
        self.weakest_group(moves, |play| {
            self.lead_liking[play.kind as usize] == best_liking
        })
    }

    fn feed_teammate(&self, moves: &[Pattern]) -> Option<Pattern> {
        let wanted = if self.teammate_cards == TWO_CARDS {
            Kind::Pair
        } else {
            Kind::Single
        };
        let lowest_of = |kind: Kind| {
            let mut lowest: Option<&Pattern> = None;
            for play in moves {
                if play.kind == kind && self.is_lower(play, lowest) {
                    lowest = Some(play);
                }
            }
            lowest.copied()
        };
        let lowest = lowest_of(wanted);
        if lowest.is_none() && wanted == Kind::Pair {
            return lowest_of(Kind::Single);
        }
        lowest
    }

    // The weakest group that is not a control and whose play `wanted` accepts: the one with
    // the most low cards, then the lowest.
    fn weakest_group(
        &self,
        moves: &[Pattern],
        wanted: impl Fn(&Pattern) -> bool,
    ) -> Option<Pattern> {
        let mut best: Option<Pattern> = None;
        let mut best_low = -1;
        for (index, group) in self.groups.iter().enumerate() {
            if self.is_control(index) {
                continue;
            }
            let Some(play) = self.usable(group, moves).filter(&wanted) else {
                continue;
            };
            let low_count = self.low_cards(&play);
            if low_count > best_low
                || (low_count == best_low && self.is_lower(&play, best.as_ref()))
            {
                best = Some(play);
                best_low = low_count;
            }
        }
        best
    }

    fn low_cards(&self, play: &Pattern) -> i32 {
        let counts = play.spent_counts();
        let low_limit = self.rank_of(LOW_LIMIT_RANK as i32);
        let mut low_count = 0;
        for (rank, &count) in counts.iter().enumerate() {
            if self.rank_of(rank as i32) < low_limit {
                low_count += i32::from(count);
            }
        }
        low_count
    }

    // Returns the legal play matching `group`. A 2 or joker is never a kicker, so a group
    // carrying one is played without kickers.
    fn usable(&self, group: &Pattern, moves: &[Pattern]) -> Option<Pattern> {
        let carries_high = group
            .kickers
            .iter()
            .enumerate()
            .any(|(rank, &count)| count > 0 && self.rank_of(rank as i32) >= ranks::TWO as i32);
        let wanted = if carries_high { bare(group) } else { *group };
        moves
            .iter()
            .find(|play| play.same_reading(&wanted))
            .copied()
    }

    fn best_scored(&mut self, moves: &[Pattern]) -> Pattern {
        let mut best = moves[0];
        let mut best_score = f64::NEG_INFINITY;
        for play in moves {
            let score = self.scorer.score_play(play);
            if score > best_score {
                best_score = score;
                best = *play;
            }
        }
        best
    }

    // `FollowPolicy.choose` with no card counting and no seat roles.
    fn follow(&mut self, legal: &[Pattern], kept: &mut Vec<Pattern>) -> Pattern {
        if let Some(play) = self.going_out(legal) {
            return play;
        }
        let teammate_owns = self.view.owner == self.teammate;
        if teammate_owns && self.leaves_it_to_teammate() {
            return Pattern::pass();
        }
        let open_high = self.high_cards_open();
        let open_bombs = self.bombs_open();
        kept.clear();
        for play in legal {
            if play.is_bomb() {
                if open_bombs && !teammate_owns {
                    kept.push(*play);
                }
            } else if play.kind != Kind::Single
                || self.rank_of(play.main_rank) < ranks::TWO as i32
                || open_high
            {
                kept.push(*play);
            }
        }
        self.best_response(kept)
    }

    fn spite(&self) -> f64 {
        GRUDGE * MEMORY
    }

    // A grudge against the teammate who owns the trick makes covering for them less likely.
    fn leaves_it_to_teammate(&self) -> bool {
        let team_cooperation = COOPERATION.max((COOPERATION + LOYALTY).min(MAX_COOPERATION));
        self.roll() < team_cooperation / (1.0 + self.spite())
    }

    // A repeatable roll from 0 to 1 for this decision (`BotPosition.roll`).
    fn roll(&self) -> f64 {
        let history = u64::from(self.view.current.is_some());
        let state = ranks::count_key(&self.view.own) ^ (history << HISTORY_SHIFT);
        Pcg32::seeded(SEARCH_SEED ^ state).next_float()
    }

    fn high_cards_open(&self) -> bool {
        let landlord = self.view.landlord as i32;
        let blocks_landlord = !self.is_landlord() && self.view.owner == landlord;
        let stops_opponent = self.opponent_cards <= self.weights.block_cards;
        blocks_landlord || stops_opponent || self.forced_win()
    }

    fn bombs_open(&self) -> bool {
        if self.forced_win() || self.opponent_cards <= self.weights.block_cards {
            return true;
        }
        let landlord_cards = self.view.remaining[self.view.landlord];
        let bar = f64::from(self.weights.runaway_cards) + BOMB_SHIFT;
        f64::from(landlord_cards) <= bar && !self.is_landlord()
    }

    fn best_response(&mut self, moves: &[Pattern]) -> Pattern {
        let mut best: Option<Pattern> = None;
        let mut best_score = self.scorer.score_pass();
        let spite = self.spite();
        for play in moves {
            let score = self.scorer.score_play(play) + spite;
            let is_tie = best.is_some() && random::is_equal_approx(score, best_score);
            if score > best_score || (is_tie && best.is_some_and(|best| play.key < best.key)) {
                best = Some(*play);
                best_score = score;
            }
        }
        best.unwrap_or_else(Pattern::pass)
    }
}

/// Returns the other peasant's seat, or -1 for the landlord.
fn teammate_of(seat: usize, landlord: usize) -> i32 {
    if seat == landlord {
        return NO_SEAT;
    }
    (0..SEATS)
        .find(|&other| other != seat && other != landlord)
        .map_or(NO_SEAT, |other| other as i32)
}

fn bare(group: &Pattern) -> Pattern {
    let kind = if group.chain_length > 1 {
        Kind::Airplane
    } else {
        Kind::Trio
    };
    let body = group.card_count - group.kicker_count;
    let none = [0; ranks::COUNT];
    Pattern::new(
        kind,
        group.main_rank,
        group.chain_length,
        body,
        none,
        group.effective_rank(),
    )
}
