class_name PoorPeasantsEffect
extends ModifierEffect
## Poor Peasants Association: scored cards printed from low_rank to high_rank score their
## own Grain times a multiplier (in hundredths), for the holder and the holder's teammate
## (SeatScope). Own Grain is the printed Grain (raised if Model); flat Grain from other
## hooks is not multiplied.

## Parameter key: lowest rank it multiplies.
const LOW_RANK: String = "low_rank"
## Parameter key: highest rank it multiplies.
const HIGH_RANK: String = "high_rank"
## Parameter key: multiplier for a card's own Grain, in hundredths.
const TIMES_PERCENT_GRAIN: String = "times_percent_grain"


## Returns the parameters the effect needs: the rank range and the factor.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([LOW_RANK, HIGH_RANK, TIMES_PERCENT_GRAIN])


## Returns the parameters that must be valid ranks: both bounds of the range.
func rank_parameters() -> PackedStringArray:
	return PackedStringArray([LOW_RANK, HIGH_RANK])


## Adds the extra from multiplying a scored card's own Grain, for cards in the rank range.
func card_scored(context: CardContext) -> void:
	var rank: int = context.card.base_rank()
	if rank >= parameters[LOW_RANK] and rank <= parameters[HIGH_RANK]:
		context.grain += fraction(context.own_grain * (parameters[TIMES_PERCENT_GRAIN] - 100))
