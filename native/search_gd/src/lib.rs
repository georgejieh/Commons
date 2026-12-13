//! Exposes the search rollouts to GDScript as the `NativeSearch` class: one `roll_many`,
//! `rank` or `rank_inferred` call per decision, packed arrays in and out.

use godot::prelude::*;
use search::deal::Deal;
use search::decision::{self, Decision};
use search::infer::{self, Inference, PastPlay};
use search::rank::{self, Halving, Tally};

struct SearchExtension;

// Required by gdext: the engine calls the library's entry point through the C interface.
#[gdextension]
unsafe impl ExtensionLibrary for SearchExtension {}

/// Plays the rollouts of one Expert decision.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct NativeSearch {
    // The deals the last `rank_inferred` call played, three hands of per-rank counts each.
    last_deals: Vec<u8>,
}

#[godot_api]
impl NativeSearch {
    /// Plays every candidate on every sample and returns one byte per sample and candidate,
    /// sample by sample: 1 when the searching seat's side wins. The arrays are laid out as
    /// `tools/search_encoding.gd` writes them. Returns an empty array for input it cannot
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
    /// `tools/search_encoding.gd` writes it). `halving` holds the most rollouts, the deals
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
        let Some(halving) = decode_halving(halving.as_slice()) else {
            godot_error!("NativeSearch.rank: cannot read the budget");
            return PackedInt32Array::new();
        };
        packed_tallies(rank::rank(&decision, &deal, &halving))
    }

    /// Ranks as `rank` does on deals drawn by how well they explain the plays so far.
    /// `deal` holds the deal as `rank` reads it, then the plays and passes of the round in
    /// order, each as the seat, the play as `tools/search_encoding.gd` writes it and the
    /// counts of the cards spent. `inference` holds the candidate deals dealt per deal kept
    /// (0 or 1 for none), the factor for a past decision where the rollout policy passes
    /// and the seat played or the other way round, and the factor for one where both play
    /// but not the same play. With inference off it returns what `rank` returns. The deals
    /// it played are kept for `last_deals`.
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
        let Some(input) = Input::read(&rules, &weights, &position, &deal, &inference) else {
            return PackedInt32Array::new();
        };
        let Some(halving) = decode_halving(halving.as_slice()) else {
            godot_error!("NativeSearch.rank_inferred: cannot read the budget");
            return PackedInt32Array::new();
        };
        let ranked = rank::rank_inferred(
            &input.decision,
            &input.deal,
            &input.history,
            &input.inference,
            &halving,
        );
        self.last_deals.clear();
        let Some((tallies, worlds)) = ranked else {
            return PackedInt32Array::new();
        };
        self.last_deals
            .extend(worlds.iter().flatten().flatten().copied());
        packed_tallies(Some(tallies))
    }

    /// Returns the deals the last `rank_inferred` call played, each three hands of per-rank
    /// counts in seat order; empty when it rolled nothing out or refused its input.
    #[func]
    fn last_deals(&self) -> PackedByteArray {
        PackedByteArray::from(self.last_deals.as_slice())
    }

    /// Returns the deals `rank_inferred` plays on the same input when its ranking plays
    /// `count` deals, each three hands of per-rank counts in seat order, or an empty array
    /// for input it cannot read or cards it cannot deal.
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
        let Some(input) = Input::read(&rules, &weights, &position, &deal, &inference) else {
            return PackedByteArray::new();
        };
        let Some(worlds) = usize::try_from(count).ok().and_then(|count| {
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
        let bytes: Vec<u8> = worlds.iter().flatten().flatten().copied().collect();
        PackedByteArray::from(bytes.as_slice())
    }
}

// What `rank_inferred` and `deals` read.
struct Input {
    decision: Decision,
    deal: Deal,
    history: Vec<PastPlay>,
    inference: Inference,
}

impl Input {
    // Reads the input, printing an error for the first part it cannot read.
    fn read(
        rules: &PackedInt64Array,
        weights: &PackedFloat64Array,
        position: &PackedInt64Array,
        deal: &PackedInt64Array,
        inference: &PackedFloat64Array,
    ) -> Option<Self> {
        let Some(decision) =
            Decision::decode(rules.as_slice(), weights.as_slice(), position.as_slice())
        else {
            godot_error!("NativeSearch: cannot read the decision");
            return None;
        };
        let (deal, history) = deal
            .as_slice()
            .split_at_checked(search::deal::ENCODED_LENGTH)
            .unwrap_or_default();
        let Some(deal) = Deal::decode(deal, decision.seat, decision.landlord) else {
            godot_error!("NativeSearch: cannot read the deal");
            return None;
        };
        let Some(history) = infer::decode_history(history) else {
            godot_error!("NativeSearch: cannot read the history");
            return None;
        };
        let Some(inference) = Inference::decode(inference.as_slice()) else {
            godot_error!("NativeSearch: cannot read the inference settings");
            return None;
        };
        Some(Self {
            decision,
            deal,
            history,
            inference,
        })
    }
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

// Reads the budget, the first round's deals and the plays to keep, each at least 1, and the
// protected play's index or -1.
fn decode_halving(values: &[i64]) -> Option<Halving> {
    let [budget, first, keep, protect] = values else {
        return None;
    };
    let read = |value: &i64| usize::try_from(*value).ok().filter(|&value| value > 0);
    Some(Halving {
        budget: read(budget)?,
        first: read(first)?,
        keep: read(keep)?,
        protect: usize::try_from(*protect).ok(),
    })
}
