class_name ReversedRanks
extends RefCounted
## Shared helper for effects that reverse rank order.


## Reverses the rank map in place. `step` is the gap between printed ranks: 1, or
## Standing.STEP for standings, which turn about Standing.TURN so they stay on the shared
## scale.
static func reverse(rank_map: PackedByteArray, step: int = 1) -> void:
	var top: int = Ranks.COUNT - 1 if step == 1 else Standing.TURN
	for rank: int in Ranks.COUNT:
		rank_map[rank] = top - rank_map[rank]
