class_name ClassLabelEffect
extends ModifierEffect
## Class Label: while the holder is landlord, each rank the holder holds only stamped cards
## of is lifted above the 2s and below the jokers, keeping printed order among such ranks.
## A rank map is per rank, so one unstamped card of a rank prevents the lift.


## Lifts each rank held only as stamped cards above the 2s and below the jokers, while the
## holder is landlord.
func build_rank_map(context: RankMapContext) -> void:
	if context.landlord != holder_seat or context.stamped == 0:
		return
	for rank: int in Ranks.TWO:
		if context.stamped & (1 << rank) == 0:
			continue
		var top: int = _top_below_jokers(context.rank_map, rank)
		if context.rank_map[rank] < context.rank_map[top]:
			RankShift.move_above(context.rank_map, rank, top, context.step)


static func _top_below_jokers(rank_map: PackedByteArray, rank: int) -> int:
	var top: int = Ranks.TWO
	for other: int in Ranks.TWO + 1:
		if other != rank and rank_map[other] > rank_map[top]:
			top = other
	return top
