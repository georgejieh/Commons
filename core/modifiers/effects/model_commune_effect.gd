class_name ModelCommuneEffect
extends ModifierEffect
## Model Commune: when the peasants win a round and the holder's teammate went out first,
## the round's Commons is multiplied before it is split.

## Parameter key: Commons multiplier, in hundredths.
const TIMES_PERCENT_COMMONS: String = "times_percent_commons"


## Returns the parameters the effect needs: the Commons factor.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([TIMES_PERCENT_COMMONS])


## Multiplies the Commons when the peasants win and the holder's teammate went out first.
func round_end(context: RoundContext) -> void:
	var peasants_won: bool = context.winner != Seats.NONE and context.winner != context.landlord
	if holder_seat == context.landlord or not peasants_won or context.winner == holder_seat:
		return
	context.commons_scale *= fraction(parameters[TIMES_PERCENT_COMMONS])
	memo.fire()
