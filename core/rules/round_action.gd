class_name RoundAction
extends RefCounted
## What a seat does on its turn. No cards means a pass. A play names its cards and may name
## its reading; otherwise the strongest reading the round allows is used.

## Seat acting.
var seat: int
## IDs of the cards played; empty for a pass.
var card_ids: Array[int]
## Reading the seat names for its cards, or null to use the strongest the round allows.
var reading: Pattern = null


func _init(acting_seat: int, cards: Array[int] = []) -> void:
	seat = acting_seat
	card_ids = cards


## Returns a play of `cards`, as the seat holds them.
static func from_cards(acting_seat: int, cards: Array[CardInstance]) -> RoundAction:
	var ids: Array[int] = []
	for card: CardInstance in cards:
		ids.append(card.id())
	return RoundAction.new(acting_seat, ids)
