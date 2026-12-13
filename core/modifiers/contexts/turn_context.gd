class_name TurnContext
extends RefCounted
## Passed to the turn-taken hook after each real play or pass, never for a preview, so
## effects may count here in their own CadreMemo.

## The seat that took the turn.
var seat: int
## The round's landlord seat.
var landlord: int
## The play, or null for a pass.
var pattern: Pattern
## Cards left in the seat's hand after the turn.
var cards_left: int
## The run's player, whose Resentment and coupons hooks may raise.
var player: int
## Resentment to add to the player; hooks may modify it.
var resentment: int = 0
## Coupons to add to the player; hooks may modify it.
var coupons: int = 0


func _init(
	seat_value: int,
	landlord_value: int,
	pattern_value: Pattern,
	cards_left_value: int,
	player_value: int,
) -> void:
	seat = seat_value
	landlord = landlord_value
	pattern = pattern_value
	cards_left = cards_left_value
	player = player_value


## Returns true when the seat passed.
func is_pass() -> bool:
	return pattern == null


## Returns true for a Bomb or a Rocket.
func is_bomb() -> bool:
	return pattern != null and pattern.is_bomb()
