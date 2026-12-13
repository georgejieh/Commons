class_name PlayFacts
extends RefCounted
## Round facts about the play being scored, for hooks that read them: the landlord, the cards
## the seat keeps after the play, and each seat's play count and last Grain.

## The round's landlord seat, or Seats.NONE when it has none.
var landlord: int = Seats.NONE
## Cards the seat has left after the play, or -1 when unknown.
var cards_left: int = -1
## Number of plays each seat has made this round, before the one being scored.
var seat_plays: PackedInt32Array = PackedInt32Array()
## The Grain each seat's last play scored this round.
var seat_grain: PackedFloat64Array = PackedFloat64Array()
## The run's Year in play, from 1, or 0 outside a run.
var year: int = 0


func _init(
	landlord_value: int,
	cards_left_value: int,
	seat_plays_value: PackedInt32Array,
	seat_grain_value: PackedFloat64Array,
	year_value: int = 0
) -> void:
	landlord = landlord_value
	cards_left = cards_left_value
	seat_plays = seat_plays_value
	seat_grain = seat_grain_value
	year = year_value
