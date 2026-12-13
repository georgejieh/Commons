class_name ShockBrigadeEffect
extends ModifierEffect
## Shortens the minimum Straight length for the holder's seat only. Other seats can answer
## a shorter Straight only with a Bomb or the Rocket.

## Parameter key: shortest Straight the holder may play, in cards.
const LENGTH: String = "length"


## Requires the minimum length.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([LENGTH])


## Lowers the holder's minimum Straight length to the parameter.
func build_ruleset(context: RulesetContext) -> void:
	context.params.min_straight_length = mini(
		context.params.min_straight_length, parameters[LENGTH]
	)
