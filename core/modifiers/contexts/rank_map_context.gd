class_name RankMapContext
extends RefCounted
## Passed to the build-rank-map hook.

## The seat being built.
var seat: int
## The round's landlord seat.
var landlord: int
## True once a bomb has been played in this trick.
var trick_bombed: bool
## Bit mask of base ranks whose every card in the seat's hand carries the seat's own stamp;
## 0 outside a round.
var stamped: int = 0
## Effective rank per base rank; hooks may modify it.
var rank_map: PackedByteArray
## Gap between adjacent printed ranks in `rank_map`: 1 for a seat's order, Standing.STEP
## for standings. Effects pass it to RankShift and ReversedRanks.
var step: int = 1


func _init(
	seat_value: int,
	landlord_value: int,
	trick_bombed_value: bool,
	rank_map_value: PackedByteArray,
) -> void:
	seat = seat_value
	landlord = landlord_value
	trick_bombed = trick_bombed_value
	rank_map = rank_map_value
