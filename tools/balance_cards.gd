class_name BalanceCards
extends RefCounted
## Card orderings shared by the harness's choices: strength in the seat's rank order, then
## base rank, then ID, so the same cards always sort the same way.


## Returns the card's strength in `rank_map` (the seat's rank order, which wild ranks and
## debuffs change), or its base rank if `rank_map` has no entry for it.
static func strength(card: CardInstance, rank_map: PackedByteArray) -> int:
	return rank_map[card.base_rank()] if card.base_rank() < rank_map.size() else card.base_rank()


## Returns a copy of `cards`, weakest first if `ascending`, strongest first otherwise.
static func sorted(
	cards: Array[CardInstance], rank_map: PackedByteArray, ascending: bool
) -> Array[CardInstance]:
	var out: Array[CardInstance] = cards.duplicate()
	out.sort_custom(
		func(a: CardInstance, b: CardInstance) -> bool:
			var key_a: Vector3i = Vector3i(strength(a, rank_map), a.base_rank(), a.id())
			var key_b: Vector3i = Vector3i(strength(b, rank_map), b.base_rank(), b.id())
			return key_a < key_b if ascending else key_a > key_b
	)
	return out


## Counts per base rank.
static func counts(cards: Array[CardInstance]) -> PackedByteArray:
	var result: PackedByteArray = PackedByteArray()
	result.resize(Ranks.COUNT)
	for card: CardInstance in cards:
		result[card.base_rank()] += 1
	return result


## Returns the rank held most often in `counts_in`, among 3 up to 2 (jokers excluded). A tie
## goes to the higher rank; with no cards it returns 2.
static func most_held(counts_in: PackedByteArray) -> int:
	var best: int = Ranks.TWO
	var most: int = 0
	for rank: int in range(Ranks.THREE, Ranks.TWO + 1):
		if counts_in[rank] >= most and counts_in[rank] > 0:
			best = rank
			most = counts_in[rank]
	return best
