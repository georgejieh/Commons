class_name AdvancedCooperativeEffect
extends ModifierEffect
## Advanced Cooperative: every scored card printed from low_rank to high_rank adds flat
## Grain, for the holder and the holder's teammate (SeatScope).

## Parameter key: lowest rank that adds Grain.
const LOW_RANK: String = "low_rank"
## Parameter key: highest rank that adds Grain.
const HIGH_RANK: String = "high_rank"
## Parameter key: flat Grain each such card adds.
const GRAIN: String = "grain"


## Returns the parameters the effect needs: the rank range and the Grain.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([LOW_RANK, HIGH_RANK, GRAIN])


## Returns the parameters that must be valid ranks: both bounds of the range.
func rank_parameters() -> PackedStringArray:
	return PackedStringArray([LOW_RANK, HIGH_RANK])


## Adds Grain to a scored card printed in the rank range.
func card_scored(context: CardContext) -> void:
	var rank: int = context.card.base_rank()
	if rank >= parameters[LOW_RANK] and rank <= parameters[HIGH_RANK]:
		context.grain += parameters[GRAIN]
