//! Exposes the search rollouts to GDScript as the `NativeSearch` class: one `roll_many` or
//! `rank` call per decision, packed arrays in and out.

use godot::prelude::*;
use search::deal::Deal;
use search::decision::{self, Decision};
use search::rank::{self, Halving};

struct SearchExtension;

// Required by gdext: the engine calls the library's entry point through the C interface.
#[gdextension]
unsafe impl ExtensionLibrary for SearchExtension {}

/// Plays the rollouts of one Expert decision.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct NativeSearch;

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
        let Some(tallies) = rank::rank(&decision, &deal, &halving) else {
            return PackedInt32Array::new();
        };
        let mut results = Vec::with_capacity(2 * tallies.len());
        for tally in tallies {
            results.push(tally.deals as i32);
            results.push(tally.wins as i32);
        }
        PackedInt32Array::from(results.as_slice())
    }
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
