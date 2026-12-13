class_name SupplyCooperativeEffect
extends ReformEffect
## Supply Cooperative: every envelope offers more items to choose from.

## Parameter key: number of extra items per envelope.
const CHOICES: String = "choices"


## Requires the number of extra choices.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CHOICES])


## Returns the extra items in every envelope.
func extra_envelope_choices() -> int:
	return parameters[CHOICES]
