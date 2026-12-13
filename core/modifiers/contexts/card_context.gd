class_name CardContext
extends RefCounted
## Passed to the card scored hook.

## The seat whose card is being scored.
var seat: int
## True when that seat is the landlord.
var is_landlord: bool
## The round's landlord, or Seats.NONE outside a round.
var landlord: int = Seats.NONE
## The card being scored.
var card: CardInstance
## This card's Grain; hooks may change it.
var grain: float
## The card's own Grain before any hook (its printed value, raised if Model). Effects that
## double a card's own Grain add this, so hook order does not matter.
var own_grain: float
## The card's printed Grain, before Model raised it.
var printed_grain: float


func _init(
	seat_value: int,
	is_landlord_value: bool,
	card_value: CardInstance,
	grain_value: float,
) -> void:
	seat = seat_value
	is_landlord = is_landlord_value
	card = card_value
	grain = grain_value
	own_grain = grain_value
	printed_grain = grain_value
