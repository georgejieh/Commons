//! Exposes the search rollouts to GDScript as the `NativeSearch` class: one `roll_many` call
//! per decision, packed arrays in and out.

use godot::prelude::*;
use search::decision::{self, Decision};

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
}
