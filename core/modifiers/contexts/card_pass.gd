class_name CardPass
extends RefCounted
## Cards a debuff moved from one hand to another before play.

## The seat the cards left.
var from_seat: int
## The seat the cards went to.
var to_seat: int
## IDs of the cards moved (a copy).
var card_ids: Array[int]
## ID of the debuff that moved them.
var debuff: String


func _init(from_value: int, to_value: int, ids: Array[int], cause: String) -> void:
	from_seat = from_value
	to_seat = to_value
	card_ids = ids.duplicate()
	debuff = cause
