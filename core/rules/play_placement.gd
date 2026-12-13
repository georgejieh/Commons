class_name PlayPlacement
extends RefCounted
## Works out the rank each physical card stands for in a reading. Natural cards, and as many
## wild cards as the reading allows, stand for their own rank, lowest rank then lowest ID
## first. The other wild cards fill the open slots in that order, body before kickers.


## Returns the rank each card stands for, in the order of `cards`.
static func stands_for(cards: Array[CardInstance], pattern: Pattern) -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	for card: CardInstance in cards:
		result.append(card.base_rank())
	if pattern.spent.is_empty():
		return result
	var open: PackedByteArray = pattern.counts()
	var order: Array[int] = []
	for index: int in cards.size():
		order.append(index)
	order.sort_custom(func(a: int, b: int) -> bool: return _placed_before(cards[a], cards[b]))
	var waiting: Array[int] = []
	for index: int in order:
		var rank: int = cards[index].base_rank()
		if open[rank] > 0:
			open[rank] -= 1
		else:
			waiting.append(index)
	var slots: PackedByteArray = _slots(pattern, open)
	for slot_index: int in waiting.size():
		result[waiting[slot_index]] = slots[slot_index]
	return result


## Returns true when a card of `rank` is scored as body, not kicker. Every card of a rocket
## is body.
static func is_body(rank: int, pattern: Pattern) -> bool:
	if pattern.type == Pattern.Type.ROCKET:
		return true
	return rank >= pattern.main_rank and rank < pattern.main_rank + pattern.chain_length


# Returns the open slots: body ranks first, then kicker ranks, each low to high.
static func _slots(pattern: Pattern, open: PackedByteArray) -> PackedByteArray:
	var body: PackedByteArray = PackedByteArray()
	var kickers: PackedByteArray = PackedByteArray()
	for rank: int in Ranks.COUNT:
		for _copy: int in open[rank]:
			if is_body(rank, pattern):
				body.append(rank)
			else:
				kickers.append(rank)
	body.append_array(kickers)
	return body


static func _placed_before(first: CardInstance, second: CardInstance) -> bool:
	if first.base_rank() != second.base_rank():
		return first.base_rank() < second.base_rank()
	return first.id() < second.id()
