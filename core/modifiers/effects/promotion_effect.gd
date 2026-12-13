class_name PromotionEffect
extends ModifierEffect
## Promotion of the Masses: moves one rank just above another in the holder's rank map only
## (SeatScope), shifting the ranks between to make room.

## Parameter key: the rank that moves.
const RANK: String = "rank"
## Parameter key: the rank it moves just above.
const ABOVE: String = "above"


## Returns the parameters the effect needs: the rank and the rank to move above.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RANK, ABOVE])


## Returns the parameters that must be valid ranks: both.
func rank_parameters() -> PackedStringArray:
	return required_parameters()


## Moves the rank just above the other in the holder's rank map.
func build_rank_map(context: RankMapContext) -> void:
	RankShift.move_above(context.rank_map, parameters[RANK], parameters[ABOVE], context.step)
