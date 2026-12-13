class_name PlayOrder
extends RefCounted
## Orders a play's cards for display on the trick: the body of its reading first, low to
## high with each rank grouped, then the kickers low to high. A wild card sorts with the
## rank it stands for, after the natural cards of that rank. Ranks are printed ranks, not
## any seat's rank order, so a pair run reads the same at every seat.


## Indices of `cards` in display order for `reading`; with no reading, low to high by
## printed rank. `stands` is the PlayPlacement.stands_for result, if the caller already has it.
static func arrange(
	cards: Array[CardInstance], reading: Pattern = null, stands: PackedByteArray = PackedByteArray()
) -> Array[int]:
	if reading == null:
		stands = PackedByteArray()
		for card: CardInstance in cards:
			stands.append(card.base_rank())
	elif stands.is_empty():
		stands = PlayPlacement.stands_for(cards, reading)
	var keys: Array[Array] = []
	for index: int in cards.size():
		var card: CardInstance = cards[index]
		var kicker: int = 0
		if reading != null and not PlayPlacement.is_body(stands[index], reading):
			kicker = 1
		var stand_in: int = 1 if stands[index] != card.base_rank() else 0
		keys.append([kicker, stands[index], stand_in, card.suit(), card.id(), index])
	keys.sort_custom(_before)
	var order: Array[int] = []
	for key: Array in keys:
		order.append(int(key[-1]))
	return order


static func _before(a: Array, b: Array) -> bool:
	for column: int in a.size():
		if a[column] != b[column]:
			return a[column] < b[column]
	return false
