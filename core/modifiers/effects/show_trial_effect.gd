class_name ShowTrialEffect
extends ModifierEffect
## Multiplies the Zeal of the holder's Bombs and Rockets; each one the player plays adds
## Resentment.

## Parameter key: factor applied to a Bomb or Rocket's Zeal, in hundredths.
const TIMES_PERCENT_ZEAL: String = "times_percent_zeal"
## Parameter key: Resentment each Bomb or Rocket the player plays adds.
const RESENTMENT: String = "resentment"


## Requires the Zeal factor and the Resentment.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([TIMES_PERCENT_ZEAL, RESENTMENT])


## Multiplies the Zeal of a Bomb or Rocket.
func play_scored(context: PlayContext) -> void:
	if context.pattern.is_bomb():
		context.mul_zeal *= fraction(parameters[TIMES_PERCENT_ZEAL])


## Adds Resentment when the player plays a Bomb or Rocket.
func turn_taken(context: TurnContext) -> void:
	if context.seat == holder_seat and context.seat == context.player and context.is_bomb():
		context.resentment += parameters[RESENTMENT]
