class_name WildLeaf
extends RefCounted
## Places a hand's spare wild cards for HandDecomposer's leaf. Each card in turn joins the
## lowest pair while loose singles and pairs outnumber the trios that could carry them,
## else the lowest single, else the highest trio, else it stays at its own rank.

var _leaf: DecompositionLeaf
# Printed counts of the hand's wild cards.
var _own: PackedByteArray


func _init(leaf: DecompositionLeaf, own: PackedByteArray) -> void:
	_leaf = leaf
	_own = own


## Returns `counts` with `spare` wild cards placed. `all_spare` is true while no wild card
## is used in a chain, so keeping them all at their own rank is also weighed.
func placed(
	counts: PackedByteArray, planes: PackedInt32Array, spare: int, all_spare: bool
) -> PackedByteArray:
	var result: PackedByteArray = counts.duplicate()
	var own: PackedByteArray = _own.duplicate()
	for _card: int in spare:
		var rank: int = _target(result, planes.size())
		if rank == Ranks.INVALID:
			rank = _next_own(own)
		result[rank] += 1
	if not all_spare:
		return result
	var at_own: PackedByteArray = counts.duplicate()
	for rank: int in Ranks.COUNT:
		at_own[rank] += _own[rank]
	if _leaf.read(at_own, planes).score < _leaf.read(result, planes).score:
		return at_own
	return result


func _target(counts: PackedByteArray, planes: int) -> int:
	var lowest: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
	var highest_trio: int = Ranks.INVALID
	var by_count: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	for rank: int in Ranks.TWO + 1:
		var count: int = counts[rank]
		if count >= Pattern.SINGLE_WIDTH and count <= Pattern.TRIO_WIDTH:
			by_count[count] += 1
			if lowest[count] < 0:
				lowest[count] = rank
			if count == Pattern.TRIO_WIDTH:
				highest_trio = rank
	var loose: int = by_count[Pattern.SINGLE_WIDTH] + by_count[Pattern.PAIR_WIDTH]
	if lowest[Pattern.PAIR_WIDTH] >= 0 and loose > by_count[Pattern.TRIO_WIDTH] + planes:
		return lowest[Pattern.PAIR_WIDTH]
	if lowest[Pattern.SINGLE_WIDTH] >= 0:
		return lowest[Pattern.SINGLE_WIDTH]
	return highest_trio


func _next_own(own: PackedByteArray) -> int:
	for rank: int in Ranks.TWO + 1:
		if own[rank] > 0:
			own[rank] -= 1
			return rank
	return Ranks.TWO
