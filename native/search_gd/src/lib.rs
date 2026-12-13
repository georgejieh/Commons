//! Exposes the search rollouts to GDScript as the `NativeSearch` class: one `roll_many`,
//! `rank` or `rank_inferred` call per decision, packed arrays in and out, or a ranking begun
//! on a thread of its own with `begin_rank` and taken with `take_ranking`.

mod job;

use godot::prelude::*;
use job::{Inputs, RankJob, Running};
use search::deal::Deal;
use search::decision::{self, Decision};
use search::infer;
use search::rank::{self, Cost, Ranking, Tally};
use search::room;

struct SearchExtension;

// Required by gdext: the engine calls the library's entry point through the C interface.
#[gdextension]
unsafe impl ExtensionLibrary for SearchExtension {
    fn on_stage_deinit(stage: InitStage) {
        if stage == InitStage::Scene {
            job::join_abandoned();
        }
    }
}

/// Plays the rollouts of one decision. Freeing it while a ranking begun with `begin_rank`
/// still runs does not wait for the ranking: its thread owns its input, finishes on its own
/// and drops its result, and the library waits for it before it is unloaded.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct NativeSearch {
    // The deals the last `rank_inferred` call played, three hands of per-rank counts each.
    last_deals: Vec<u8>,
    // Three integers per candidate from the last `rank_inferred` call, as `last_rooms`
    // returns them.
    last_rooms: Vec<i32>,
    // What the last `rank_inferred` call cost, as `last_cost` returns it.
    last_cost: Cost,
    // The ranking `begin_rank` started and `take_ranking` has not taken.
    running: Option<Running>,
}

impl Drop for NativeSearch {
    fn drop(&mut self) {
        if let Some(running) = self.running.take() {
            running.abandon();
        }
    }
}

#[godot_api]
impl NativeSearch {
    /// Plays every candidate on every sample and returns one byte per sample and candidate,
    /// sample by sample: 1 when the searching seat's side wins. The arrays are laid out as
    /// `game/bots/search_encoding.gd` writes them. Returns an empty array for input it cannot
    /// read.
    #[func]
    fn roll_many(
        &self,
        rules: PackedInt64Array,
        weights: PackedFloat64Array,
        position: PackedInt64Array,
        hands: PackedByteArray,
    ) -> PackedByteArray {
        let Some(decision) =
            Decision::decode(rules.as_slice(), weights.as_slice(), position.as_slice())
        else {
            godot_error!("NativeSearch.roll_many: cannot read the decision");
            return PackedByteArray::new();
        };
        let Some(samples) = decision::decode_hands(hands.as_slice()) else {
            godot_error!("NativeSearch.roll_many: cannot read the hands");
            return PackedByteArray::new();
        };
        PackedByteArray::from(search::roll_many(&decision, &samples).as_slice())
    }

    /// Ranks the position's candidates, which are every play the seat considers, by
    /// sequential halving over samples the library deals from `deal` (laid out as
    /// `game/bots/search_encoding.gd` writes it). `halving` holds the most rollouts, the deals
    /// each play gets in the first round, the fewest plays left after a halving, and the
    /// index of a play never dropped or -1 for none. Returns two integers per candidate, in
    /// order: the deals it was rolled out on and the deals its side won. All are zero when a
    /// candidate empties the hand. Returns an empty array for input it cannot read or cards
    /// it cannot deal.
    #[func]
    fn rank(
        &self,
        rules: PackedInt64Array,
        weights: PackedFloat64Array,
        position: PackedInt64Array,
        deal: PackedInt64Array,
        halving: PackedInt64Array,
    ) -> PackedInt32Array {
        let Some(decision) =
            Decision::decode(rules.as_slice(), weights.as_slice(), position.as_slice())
        else {
            godot_error!("NativeSearch.rank: cannot read the decision");
            return PackedInt32Array::new();
        };
        let Some(deal) = Deal::decode(deal.as_slice(), decision.seat, decision.landlord) else {
            godot_error!("NativeSearch.rank: cannot read the deal");
            return PackedInt32Array::new();
        };
        let Some(halving) = job::decode_halving(halving.as_slice()) else {
            godot_error!("NativeSearch.rank: cannot read the budget");
            return PackedInt32Array::new();
        };
        packed_tallies(rank::rank(&decision, &deal, &halving))
    }

    /// Ranks as `rank` does on deals drawn by how well they explain the plays so far.
    /// `deal` holds the deal as `rank` reads it, then the plays and passes of the round in
    /// order, each as the seat, the play as `game/bots/search_encoding.gd` writes it and the
    /// counts of the cards spent. `inference` holds the candidate deals dealt per deal kept
    /// (0 or 1 for none), the factor for a past decision where the rollout policy passes
    /// and the seat played or the other way round, the factor for one where both play but
    /// not the same play, and the most deals kept (0 for no limit, which no play's deals then
    /// exceed). With inference off it returns what `rank` returns. The deals it played, each
    /// play's room and the cost are kept for `last_deals`, `last_rooms` and `last_cost`.
    #[func]
    fn rank_inferred(
        &mut self,
        rules: PackedInt64Array,
        weights: PackedFloat64Array,
        position: PackedInt64Array,
        deal: PackedInt64Array,
        halving: PackedInt64Array,
        inference: PackedFloat64Array,
    ) -> PackedInt32Array {
        let read = read_job(&rules, &weights, &position, &deal, &halving, &inference);
        let ranking = read.and_then(|job| job.run());
        self.keep(ranking)
    }

    /// Starts what `rank_inferred` does with the same arguments on a thread of its own and
    /// returns true; the arguments are copied before it returns. Returns false, starting
    /// nothing, for input it cannot read, while a ranking begun earlier has not been taken,
    /// or when no thread can be made.
    #[func]
    fn begin_rank(
        &mut self,
        rules: PackedInt64Array,
        weights: PackedFloat64Array,
        position: PackedInt64Array,
        deal: PackedInt64Array,
        halving: PackedInt64Array,
        inference: PackedFloat64Array,
    ) -> bool {
        if self.running.is_some() {
            godot_error!("NativeSearch.begin_rank: a ranking begun earlier has not been taken");
            return false;
        }
        let Some(job) = read_job(&rules, &weights, &position, &deal, &halving, &inference) else {
            return false;
        };
        match Running::start(job) {
            Ok(running) => {
                self.running = Some(running);
                true
            }
            Err(error) => {
                godot_error!("NativeSearch.begin_rank: cannot start a thread: {error}");
                false
            }
        }
    }

    /// Returns true once the ranking `begin_rank` started has finished, so that
    /// `take_ranking` will not wait; false while it runs or when none was begun. Never waits.
    #[func]
    fn is_ranked(&self) -> bool {
        self.running.as_ref().is_some_and(Running::is_finished)
    }

    /// Returns what `rank_inferred` returns for the ranking `begin_rank` started, waiting for
    /// it while it runs, and keeps its deals, rooms and cost for `last_deals`, `last_rooms`
    /// and `last_cost` as `rank_inferred` does. Returns an empty array when none was begun or
    /// the ranking could not deal.
    #[func]
    fn take_ranking(&mut self) -> PackedInt32Array {
        let ranking = self.running.take().and_then(Running::take);
        self.keep(ranking)
    }

    /// Returns the deals the last `rank_inferred` call played, each three hands of per-rank
    /// counts in seat order; empty when it rolled nothing out or refused its input.
    #[func]
    fn last_deals(&self) -> PackedByteArray {
        PackedByteArray::from(self.last_deals.as_slice())
    }

    /// Returns three integers per candidate of the last `rank_inferred` call, in order: the
    /// deals on which a peasant's play leaves room for its side (the landlord cannot beat
    /// the standing play without a bomb or the rocket and the partner owns it or can), the
    /// deals on which the landlord owns or can beat it, and those on which the partner owns
    /// or can beat it. All are zero for the landlord's decisions; empty after refused input.
    #[func]
    fn last_rooms(&self) -> PackedInt32Array {
        PackedInt32Array::from(self.last_rooms.as_slice())
    }

    /// Returns what the last `rank_inferred` call cost: the candidate deals replayed, the
    /// past decisions those replays asked the rollout policy about, and the rollouts played.
    #[func]
    fn last_cost(&self) -> PackedInt32Array {
        let cost = self.last_cost;
        let values = [cost.replays, cost.replayed_decisions, cost.rollouts];
        PackedInt32Array::from(values.map(|value| value as i32).as_slice())
    }

    /// Returns three bytes per candidate for the one deal `hands` (three hands of per-rank
    /// counts in seat order), 1 or 0 each: the play leaves room for a peasant's side, the
    /// landlord owns or can beat the standing play, the partner owns or can beat it, as
    /// `last_rooms` counts them. Returns an empty array for input it cannot read.
    #[func]
    fn rooms(
        &self,
        rules: PackedInt64Array,
        weights: PackedFloat64Array,
        position: PackedInt64Array,
        hands: PackedByteArray,
    ) -> PackedByteArray {
        let decision = Decision::decode(rules.as_slice(), weights.as_slice(), position.as_slice());
        let samples = decision::decode_hands(hands.as_slice());
        let (Some(decision), Some([hands])) = (decision, samples.as_deref()) else {
            godot_error!("NativeSearch.rooms: cannot read the decision or the hands");
            return PackedByteArray::new();
        };
        let mut flags = Vec::with_capacity(3 * decision.candidates.len());
        for candidate in &decision.candidates {
            let found = room::of(&decision, hands, candidate);
            flags.extend(
                [found.has_room(), found.landlord_above, found.partner_above].map(u8::from),
            );
        }
        PackedByteArray::from(flags.as_slice())
    }

    /// Returns the deals `rank_inferred` plays on the same input when its ranking plays
    /// `count` deals, or as many as the pool holds when that is fewer, each three hands of
    /// per-rank counts in seat order, or an empty array for input it cannot read or cards
    /// it cannot deal.
    #[func]
    fn deals(
        &self,
        rules: PackedInt64Array,
        weights: PackedFloat64Array,
        position: PackedInt64Array,
        deal: PackedInt64Array,
        inference: PackedFloat64Array,
        count: i64,
    ) -> PackedByteArray {
        let read = Inputs::read(
            rules.as_slice(),
            weights.as_slice(),
            position.as_slice(),
            deal.as_slice(),
            inference.as_slice(),
        );
        let input = match read {
            Ok(input) => input,
            Err(part) => {
                godot_error!("NativeSearch.deals: cannot read {part}");
                return PackedByteArray::new();
            }
        };
        let Some(drawn) = usize::try_from(count).ok().and_then(|count| {
            infer::worlds(
                &input.decision,
                &input.deal,
                &input.history,
                &input.inference,
                count,
            )
        }) else {
            return PackedByteArray::new();
        };
        let bytes: Vec<u8> = drawn.worlds.iter().flatten().flatten().copied().collect();
        PackedByteArray::from(bytes.as_slice())
    }
}

impl NativeSearch {
    // Keeps what `ranking` played, its rooms and its cost for `last_deals`, `last_rooms` and
    // `last_cost`, and returns its tallies as `rank_inferred` does; with no ranking, keeps
    // nothing and returns an empty array.
    fn keep(&mut self, ranking: Option<Ranking>) -> PackedInt32Array {
        self.last_deals.clear();
        self.last_rooms.clear();
        self.last_cost = Cost::default();
        let Some(ranking) = ranking else {
            return PackedInt32Array::new();
        };
        self.last_deals
            .extend(ranking.worlds.iter().flatten().flatten().copied());
        for tally in &ranking.tallies {
            let parts = [tally.room, tally.landlord_above, tally.partner_above];
            self.last_rooms.extend(parts.map(|part| part as i32));
        }
        self.last_cost = ranking.cost;
        packed_tallies(Some(ranking.tallies))
    }
}

// Copies the arguments of `rank_inferred` into a job, printing an error for the first part it
// cannot read.
fn read_job(
    rules: &PackedInt64Array,
    weights: &PackedFloat64Array,
    position: &PackedInt64Array,
    deal: &PackedInt64Array,
    halving: &PackedInt64Array,
    inference: &PackedFloat64Array,
) -> Option<RankJob> {
    let read = RankJob::read(
        rules.as_slice(),
        weights.as_slice(),
        position.as_slice(),
        deal.as_slice(),
        halving.as_slice(),
        inference.as_slice(),
    );
    read.map_err(|part| godot_error!("NativeSearch: cannot read {part}"))
        .ok()
}

// Two integers per play, the deals it was rolled out on and the deals its side won, or an
// empty array when nothing could be dealt.
fn packed_tallies(tallies: Option<Vec<Tally>>) -> PackedInt32Array {
    let Some(tallies) = tallies else {
        return PackedInt32Array::new();
    };
    let mut results = Vec::with_capacity(2 * tallies.len());
    for tally in tallies {
        results.push(tally.deals as i32);
        results.push(tally.wins as i32);
    }
    PackedInt32Array::from(results.as_slice())
}
