class_name Hand
extends RefCounted
## A hand's card instances plus rank counts and a bitmask of ranks present, updated in
## O(1). Rules and bot code read the counts and bitmask, not the instances.

var _cards: Array[CardInstance] = []
var _index_by_id: Dictionary[int, int] = {}
var _counts: PackedByteArray = PackedByteArray()
var _rank_mask: int = 0


func _init() -> void:
	_counts.resize(Ranks.COUNT)


## Adds `card`; returns false and changes nothing if it is already in the hand.
func add(card: CardInstance) -> bool:
	if _index_by_id.has(card.id()):
		return false
	_index_by_id[card.id()] = _cards.size()
	_cards.append(card)
	_counts[card.base_rank()] += 1
	_rank_mask |= 1 << card.base_rank()
	return true


## Removes and returns the card with `card_id`, or null if absent. The last card fills the
## gap, so order is not preserved.
func remove(card_id: int) -> CardInstance:
	if not _index_by_id.has(card_id):
		return null
	var index: int = _index_by_id[card_id]
	var card: CardInstance = _cards[index]
	var last: CardInstance = _cards[-1]
	_cards[index] = last
	_index_by_id[last.id()] = index
	_cards.resize(_cards.size() - 1)
	_index_by_id.erase(card_id)

	_counts[card.base_rank()] -= 1
	if _counts[card.base_rank()] == 0:
		_rank_mask &= ~(1 << card.base_rank())
	return card


## Returns the card with `card_id`, or null.
func find(card_id: int) -> CardInstance:
	if not _index_by_id.has(card_id):
		return null
	return _cards[_index_by_id[card_id]]


## Returns the number of cards in the hand.
func size() -> int:
	return _cards.size()


## Returns a copy of the per-rank counts.
func counts() -> PackedByteArray:
	return _counts.duplicate()


## Returns a mask with a bit set for each rank the hand has at least one card of.
func rank_mask() -> int:
	return _rank_mask


## Returns a mask of ranks whose every card in the hand carries `seat`'s stamp.
func stamp_mask(seat: int) -> int:
	var stamped: int = 0
	var plain: int = 0
	for card: CardInstance in _cards:
		if card.owner_stamp() == seat:
			stamped |= 1 << card.base_rank()
		else:
			plain |= 1 << card.base_rank()
	return stamped & ~plain


## Returns a copy of the hand's cards in no fixed order.
func cards() -> Array[CardInstance]:
	return _cards.duplicate()
