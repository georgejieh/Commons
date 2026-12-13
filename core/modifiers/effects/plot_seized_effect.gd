class_name PlotSeizedEffect
extends ModifierEffect
## Plot Seized: no plot swap while in force, and random plot cards are destroyed for the
## run when it first comes into force. With an empty plot only the swap is lost.

## Parameter key: maximum plot swaps the round allows.
const SWAPS: String = "swaps"
## Parameter key: plot cards destroyed when it first comes into force.
const CARDS: String = "cards"


## Returns the parameters the effect needs: the swap cap and the cards destroyed.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([SWAPS, CARDS])


## Caps the round's plot swaps, and destroys plot cards in the round it arrives.
func round_start(context: RoundContext) -> void:
	context.cap_swaps(parameters[SWAPS])
	if context.arrived == self:
		context.seize_plot += parameters[CARDS]
