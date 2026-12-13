class_name GrainTaxEffect
extends ModifierEffect
## Grain Tax: a percentage of what the holder banks each round is taken before it counts
## toward the Quota, rounded against the holder.

## Parameter key: percent of the holder's bank taken.
const PERCENT: String = "percent"


## Returns the parameters the effect needs: the percent.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([PERCENT])


## Adds its percent to the tax taken from the holder's bank.
func round_end(context: RoundContext) -> void:
	context.tax_percent += parameters[PERCENT]
