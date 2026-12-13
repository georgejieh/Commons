class_name PublicGranaryEffect
extends ModifierEffect
## Public Granary: each round the peasants win with the holder among them, the player's
## Famine falls, never below 0.

## Parameter key: Famine removed for each peasant win.
const FAMINE: String = "famine"


## Returns the parameters the effect needs: the Famine.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([FAMINE])


## Lowers Famine when the peasants win with the holder among them.
func round_end(context: RoundContext) -> void:
	if context.winner == Seats.NONE or holder_seat == context.landlord:
		return
	if context.side_lost(holder_seat):
		return
	context.famine_fall += parameters[FAMINE]
	memo.fire(parameters[FAMINE])
