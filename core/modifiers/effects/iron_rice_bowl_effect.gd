class_name IronRiceBowlEffect
extends ModifierEffect
## Iron Rice Bowl: the holder's plays gain flat Grain, and their Rate cannot exceed a cap.

## Parameter key: flat Grain each of the holder's plays gains.
const GRAIN: String = "grain"
## Parameter key: maximum Rate the holder's plays may score with.
const RATE_CAP: String = "rate_cap"


## Returns the parameters the effect needs: the Grain and the Rate cap.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([GRAIN, RATE_CAP])


## Adds the Grain and lowers the play's Rate cap to the parameter.
func play_scored(context: PlayContext) -> void:
	context.add_grain += parameters[GRAIN]
	context.rate_cap = minf(context.rate_cap, parameters[RATE_CAP])
