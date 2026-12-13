class_name SeatView
extends RefCounted
## All a bot receives: the public view plus copies of its own hand.

## Seat this view belongs to.
var seat: int
## What any seat may know of the round.
var public: PublicView
## The seat's own cards, counted by rank.
var own_counts: PackedByteArray
## Copies of the seat's own cards.
var own_cards: Array[CardInstance]
## Cards of each rank the seat knows the round holds: the deck as dealt, adjusted for what
## the seat set aside and brought in with its plot swap. Packed arrays copy on write, so
## the round's own counts never change through this.
var deck_counts: PackedByteArray
## Information upgrades for the player only. Bots' views never have one.
var info: InfoView = null
## Rank counts of each other seat whose hand is shown to the table, by seat. Empty while no
## hand is shown.
var exposed: Dictionary[int, PackedByteArray] = {}


func _init(
	viewing_seat: int,
	public_view: PublicView,
	counts: PackedByteArray,
	cards: Array[CardInstance],
	known_deck: PackedByteArray
) -> void:
	seat = viewing_seat
	public = public_view
	own_counts = counts
	own_cards = cards
	deck_counts = known_deck
