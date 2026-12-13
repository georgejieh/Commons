class_name DealBias
extends RefCounted
## Request for the allocation hook to deal a rank to a seat more often than chance.

## Seat that receives the rank more often.
var seat: int
## Rank whose copies the seat is likelier to be dealt.
var rank: int
## How many times likelier each copy is to reach the seat. 1 or less changes nothing and
## draws nothing from the stream.
var multiplier: float


func _init(target_seat: int, target_rank: int, target_multiplier: float) -> void:
	seat = target_seat
	rank = target_rank
	multiplier = target_multiplier
