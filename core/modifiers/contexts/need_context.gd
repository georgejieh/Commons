class_name NeedContext
extends RefCounted
## Passed to the need-settled hook after a round's Commons is split and audited: the
## player's declared need, the true need and the seats the audit caught lying.

## Value of `declared` when the player did not declare as a peasant.
const NOT_DECLARED: int = -1

## The run's player seat.
var player: int
## The round's landlord seat.
var landlord: int
## The player's declared need, or NOT_DECLARED.
var declared: int
## The need the round's cards actually had.
var true_need: int
## Every seat the audit caught lying this split, including the player's.
var caught: Array[int] = []
## Resentment the player loses; hooks may modify it.
var resentment_fall: int = 0
## Coupons the player earns; hooks may modify it.
var coupons: int = 0


func _init(
	player_value: int,
	landlord_value: int,
	declared_value: int,
	true_need_value: int,
	caught_value: Array[int],
) -> void:
	player = player_value
	landlord = landlord_value
	declared = declared_value
	true_need = true_need_value
	caught = caught_value.duplicate()


## Returns true when the player declared as a peasant and claimed no more than the true need.
func declared_honestly() -> bool:
	return declared != NOT_DECLARED and declared <= true_need


## Returns how many villagers the audit caught (every caught seat except the player).
func caught_villagers() -> int:
	return caught.filter(func(seat: int) -> bool: return seat != player).size()
