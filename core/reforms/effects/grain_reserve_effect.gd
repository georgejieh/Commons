class_name GrainReserveEffect
extends ReformEffect
## Grain Reserve: a missed Quota adds less Famine.

## Parameter key: Famine removed from a missed Quota.
const FAMINE: String = "famine"


## Requires the Famine amount.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([FAMINE])


## Returns the Famine removed from a missed Quota.
func famine_relief() -> int:
	return parameters[FAMINE]
