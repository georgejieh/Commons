class_name SharedKitchenEffect
extends ModifierEffect
## Limits the number of private-plot swaps the holder may make each round.

## Parameter key: most plot swaps allowed per round.
const SWAPS: String = "swaps"


## Requires the swap cap.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([SWAPS])


## Caps the round's plot swaps.
func round_start(context: RoundContext) -> void:
	context.cap_swaps(parameters[SWAPS])
