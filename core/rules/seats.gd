class_name Seats
extends RefCounted
## Defines seating order.

## Number of seats at the table.
const COUNT: int = 3
## How far the turn moves from one seat to the next; turn order runs up from the player.
const TURN_STEP: int = 1
## Value meaning no seat, such as before a landlord is settled or when there is no teammate.
const NONE: int = -1
## Seat of the human player.
const PLAYER: int = 0
## Villager who plays after the player, seated on the player's right.
const RIGHT: int = 1
## Villager who plays before the player, seated on the player's left (left(PLAYER)).
const LEFT: int = 2


## Returns the seat whose turn follows `seat`.
static func next(seat: int) -> int:
	return (seat + TURN_STEP) % COUNT


## Returns the other peasant's seat when `seat` is a peasant in a round with this
## `landlord`, else NONE.
static func teammate(seat: int, landlord: int) -> int:
	if landlord == NONE or seat == NONE or seat == landlord:
		return NONE
	for other: int in COUNT:
		if other != seat and other != landlord:
			return other
	return NONE


## Returns the seat on `seat`'s left, the seat before it in turn order.
static func left(seat: int) -> int:
	return (seat + COUNT - TURN_STEP) % COUNT
