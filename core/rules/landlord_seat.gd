class_name LandlordSeat
extends RefCounted
## Tracks who holds the landlord seat across the rounds of a Set. The holder keeps it until
## they lose a round, then the seat is rebid.

var _holder: int = Seats.NONE


## Returns the holder's seat, or Seats.NONE when the seat is to be bid for.
func holder() -> int:
	return _holder


## Returns true when no seat holds the landlord seat, so the next round opens with bidding.
func needs_bidding() -> bool:
	return _holder == Seats.NONE


## Sets the holder directly, as a resumed run does with its saved landlord.
func assign(seat: int) -> void:
	_holder = seat


## Keeps the holder if the landlord won the round, otherwise clears it.
func record_round(landlord_won: bool) -> void:
	if not landlord_won:
		_holder = Seats.NONE
