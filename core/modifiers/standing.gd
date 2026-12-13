class_name Standing
extends RefCounted
## A seat's rank order on a scale shared by all seats, so plays from seats with different
## orders compare fairly. Ranks start STEP apart, so a rank moved above another lands in
## the gap and nothing else moves. Only comparisons between seats read standings.

## Gap between two printed ranks, enough for every rank a Cadre may move between them. The
## highest printed rank and the gap above it fit in a key's rank bits.
const STEP: int = 16
## Standing of the lowest printed rank: one STEP up, leaving a gap below it. Reversing
## standings (ReversedRanks) puts a rank moved above the top in the gap below the bottom,
## and every value stays between 1 and 255.
const FLOOR: int = STEP
## Value that reversed standings turn about: printed ranks land on printed ranks, and a
## value in a gap lands in the mirrored gap.
const TURN: int = FLOOR * 2 + (Ranks.COUNT - 1) * STEP


## Returns every rank in printed order, STEP apart.
static func identity() -> PackedByteArray:
	return of(Ranks.identity_map())


## Returns the standings for `rank_map`, scaled to STEP apart.
static func of(rank_map: PackedByteArray) -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	result.resize(rank_map.size())
	for rank: int in rank_map.size():
		result[rank] = FLOOR + rank_map[rank] * STEP
	return result
