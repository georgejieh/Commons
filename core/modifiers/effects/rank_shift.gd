class_name RankShift
extends RefCounted
## Moves one rank to just above another in an effective-rank map, keeping the map's order
## valid. Used by Promotion of the Masses, Rehabilitation and Class Label.


## Moves `rank` just above `above`; the ranks in between shift to make room. `step` is the
## gap between printed ranks: 1, or Standing.STEP for standings. With a step above 1 the
## rank drops into the gap above `above`, and printed standings never move.
static func move_above(rank_map: PackedByteArray, rank: int, above: int, step: int = 1) -> void:
	var low: int = rank_map[rank]
	var high: int = rank_map[above]
	if low == high:
		return
	if step > 1:
		_drop_into_gap(rank_map, rank, high, step)
		return
	for other: int in Ranks.COUNT:
		var value: int = rank_map[other]
		if value > low and value <= high:
			rank_map[other] = value - 1
		elif value > high and value < low:
			rank_map[other] = value + 1
	rank_map[rank] = high if low < high else high + 1


## Returns the rank with the least map value above `rank`'s, or Ranks.INVALID if none.
static func next_up(rank_map: PackedByteArray, rank: int) -> int:
	var found: int = Ranks.INVALID
	for other: int in Ranks.COUNT:
		if rank_map[other] <= rank_map[rank]:
			continue
		if found == Ranks.INVALID or rank_map[other] < rank_map[found]:
			found = other
	return found


## Returns true for the small and the big joker.
static func is_joker(rank: int) -> bool:
	return rank == Ranks.SMALL_JOKER or rank == Ranks.BIG_JOKER


# Places `rank` just above value `high` within high's gap (the values between one printed
# standing and the next). Ranks in the gap at or below `high` stay, the rest shift up. If
# the shift would reach the next printed standing, the gap is repacked from its floor.
static func _drop_into_gap(rank_map: PackedByteArray, rank: int, high: int, step: int) -> void:
	var floor_value: int = high - high % step
	var gap_ranks: Array[int] = []
	for other: int in Ranks.COUNT:
		var value: int = rank_map[other]
		if other != rank and value > floor_value and value < floor_value + step:
			gap_ranks.append(other)
	gap_ranks.sort_custom(func(a: int, b: int) -> bool: return rank_map[a] < rank_map[b])
	var insert_at: int = 0
	while insert_at < gap_ranks.size() and rank_map[gap_ranks[insert_at]] <= high:
		insert_at += 1
	gap_ranks.insert(insert_at, rank)
	var values: PackedInt32Array = PackedInt32Array()
	var last: int = high
	for index: int in gap_ranks.size():
		var value: int = rank_map[gap_ranks[index]]
		if index >= insert_at:
			value = high + 1 if index == insert_at else maxi(value, last + 1)
			last = value
		values.append(value)
	if last >= floor_value + step:
		for index: int in gap_ranks.size():
			values[index] = floor_value + 1 + index
	for index: int in gap_ranks.size():
		rank_map[gap_ranks[index]] = values[index]
