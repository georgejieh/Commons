class_name DoubleSharePloughEffect
extends ModifierEffect
## Double Share Plough: the holder's Pair Runs may be as short as `length` pairs. Other
## seats can answer such a run only with a Bomb or the Rocket.

## Parameter key: shortest Pair Run the holder may play, in pairs.
const LENGTH: String = "length"


## Returns the parameters the effect needs: the shortest length.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([LENGTH])


## Lowers the holder's minimum Pair Run length to the parameter.
func build_ruleset(context: RulesetContext) -> void:
	context.params.min_pair_chain_length = mini(
		context.params.min_pair_chain_length, parameters[LENGTH]
	)
