class_name MassLineEffect
extends ReformEffect
## Mass Line: each round, ranks drawn with the deal are wild for the player's seat only.
## RunLoop draws them on the deal stream after the deal, so the deal itself is unchanged.

## Parameter key: number of ranks drawn wild each round.
const RANKS: String = "ranks"


## Requires the number of ranks.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RANKS])


## Returns the number of ranks drawn wild each round.
func wild_ranks_per_round() -> int:
	return parameters[RANKS]
