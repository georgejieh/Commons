class_name EnlargedCommitteeEffect
extends ReformEffect
## Enlarged Committee: lets the player hold more Cadres.

## Parameter key: number of extra Cadres.
const CADRES: String = "cadres"


## Requires the number of extra Cadres.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CADRES])


## Returns the extra Cadres.
func extra_cadres() -> int:
	return parameters[CADRES]
