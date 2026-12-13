class_name WildReference
extends RefCounted
## Brute-force reference for wild ranks: tries every way to assign a set's wild cards a rank
## from 3 to 2 and classifies each. Slow, so it only checks MoveGenerator and Readings.


static func rules(wild: Array[int], big_bombs: bool, rocket_on_top: bool = true) -> RuleSet:
	var params: RuleParams = RuleSet.DEFAULT_PARAMS.copy()
	params.wild_ranks = wild.duplicate()
	params.five_plus_is_bomb = big_bombs
	params.rocket_above_wild_bomb = rocket_on_top
	return RuleSet.new(params)


## Returns every legal reading of exactly these printed cards, by identity.
static func readings(
	printed: PackedByteArray, rule_set: RuleSet, map: PackedByteArray
) -> Dictionary[int, Pattern]:
	var reading: PackedByteArray = printed.duplicate()
	var wilds: int = 0
	for rank: int in rule_set.wild_ranks():
		wilds += reading[rank]
		reading[rank] = 0
	var found: Dictionary[int, Pattern] = {}
	_spread(0, wilds, reading, printed, rule_set, map, found)
	return found


## Returns every sub-multiset of a hand.
static func subsets(counts: PackedByteArray) -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = []
	var picked: PackedByteArray = PackedByteArray()
	picked.resize(Ranks.COUNT)
	while true:
		result.append(picked.duplicate())
		var rank: int = 0
		while rank < Ranks.COUNT and picked[rank] == counts[rank]:
			picked[rank] = 0
			rank += 1
		if rank == Ranks.COUNT:
			return result
		picked[rank] += 1
	return result


## Returns the features a comparison uses: type, main rank, length, card count and bomb kind.
static func shape_of(pattern: Pattern) -> String:
	var kind: int = 0
	if pattern.type == Pattern.Type.BOMB:
		kind = PlayComparator.bomb_kind(pattern)
	return (
		"%d %d %d %d %d"
		% [pattern.type, pattern.main_rank, pattern.chain_length, pattern.card_count, kind]
	)


## Returns true if a generated move has the reading's shape, or is a bomb of the same rank
## and size that beats it.
static func covered(reading: Pattern, moves: Array[Pattern], rule_set: RuleSet) -> bool:
	for move: Pattern in moves:
		if shape_of(move) == shape_of(reading):
			return true
		var same_bomb: bool = (
			move.type == Pattern.Type.BOMB
			and reading.type == Pattern.Type.BOMB
			and move.main_rank == reading.main_rank
			and move.card_count == reading.card_count
		)
		if same_bomb and PlayComparator.beats(move, reading, rule_set):
			return true
	return false


static func wild_cards(counts: PackedByteArray, rule_set: RuleSet) -> int:
	var total: int = 0
	for rank: int in rule_set.wild_ranks():
		total += counts[rank]
	return total


static func _spread(
	rank: int,
	wilds_left: int,
	reading: PackedByteArray,
	printed: PackedByteArray,
	rule_set: RuleSet,
	map: PackedByteArray,
	found: Dictionary[int, Pattern]
) -> void:
	if rank > Ranks.TWO:
		if wilds_left == 0:
			_read(reading, printed, rule_set, map, found)
		return
	for extra: int in wilds_left + 1:
		reading[rank] += extra
		_spread(rank + 1, wilds_left - extra, reading, printed, rule_set, map, found)
		reading[rank] -= extra


static func _read(
	reading: PackedByteArray,
	printed: PackedByteArray,
	rule_set: RuleSet,
	map: PackedByteArray,
	found: Dictionary[int, Pattern]
) -> void:
	var classified: Classification = Classifier.classify(reading, rule_set, map)
	if not classified.is_valid():
		return
	var own: int = 0
	for rank: int in Ranks.COUNT:
		own += mini(reading[rank], printed[rank])
	if own == 0:
		return
	classified.pattern.spend(printed)
	found[classified.pattern.identity()] = classified.pattern
