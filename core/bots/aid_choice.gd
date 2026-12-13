class_name AidChoice
extends RefCounted
## Picks the cards a villager gives its teammate under Mutual Aid: the lowest singletons
## first (not jokers of a rocket), then the lowest remaining cards.


## Returns the IDs of up to `count` cards to hand over, lowest first by `rank_map`, with
## singletons ahead of the rest.
static func choose(view: SeatView, rank_map: PackedByteArray, count: int) -> Array[int]:
	var loose: Array[CardInstance] = []
	var rest: Array[CardInstance] = []
	var has_rocket: bool = (
		view.own_counts[Ranks.SMALL_JOKER] > 0 and view.own_counts[Ranks.BIG_JOKER] > 0
	)
	for card: CardInstance in view.own_cards:
		var rank: int = card.base_rank()
		var is_alone: bool = view.own_counts[rank] == 1
		if is_alone and not (has_rocket and rank >= Ranks.SMALL_JOKER):
			loose.append(card)
		else:
			rest.append(card)
	var lowest_first: Callable = func(a: CardInstance, b: CardInstance) -> bool:
		return _below(a, b, rank_map)
	loose.sort_custom(lowest_first)
	rest.sort_custom(lowest_first)
	var chosen: Array[int] = []
	for card: CardInstance in loose + rest:
		if chosen.size() >= count:
			break
		chosen.append(card.id())
	return chosen


static func _below(a: CardInstance, b: CardInstance, rank_map: PackedByteArray) -> bool:
	var a_rank: int = rank_map[a.base_rank()]
	var b_rank: int = rank_map[b.base_rank()]
	if a_rank != b_rank:
		return a_rank < b_rank
	return a.id() < b.id()
