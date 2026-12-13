class_name PrizeExhibitEffect
extends ModifierEffect
## Prize Exhibit: Model cards the holder scores give their printed Grain times a multiplier
## (in hundredths) instead of the normal Model bonus. Flat Grain from other hooks is not
## multiplied.

## Parameter key: multiplier for a Model card's printed Grain, in hundredths.
const TIMES_PERCENT_GRAIN: String = "times_percent_grain"


## Returns the parameters the effect needs: the factor.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([TIMES_PERCENT_GRAIN])


## Sets a scored Model card's Grain to its printed Grain times the factor.
func card_scored(context: CardContext) -> void:
	if context.card.enhancement_id() != CardInstance.MODEL:
		return
	var wanted: float = fraction(context.printed_grain * parameters[TIMES_PERCENT_GRAIN])
	context.grain += wanted - context.own_grain
