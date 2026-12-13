class_name Readings
extends RefCounted
## Lists every legal reading of one set of cards, strongest first: bombs and the rocket in
## the order they beat each other, then other readings by highest Pattern.Type, effective
## main rank and kicker ranks. Cards without a wild card give one reading or none.


## Returns the readings of cards whose printed rank counts are `counts`, strongest first.
static func of(
	counts: PackedByteArray, rules: RuleSet, rank_map: PackedByteArray
) -> Array[Pattern]:
	var result: Array[Pattern] = []
	if WildSupply.of(counts, rules) == null:
		var classified: Classification = Classifier.classify(counts, rules, rank_map)
		if classified.is_valid():
			result.append(classified.pattern)
		return result
	result = MoveGenerator.exact(counts, rules, rank_map)
	result.sort_custom(func(a: Pattern, b: Pattern) -> bool: return stronger(a, b, rules))
	return result


## Returns `reading` keyed in the rank map and with the cards it spends if it is a legal
## reading of exactly these printed cards, or null if not.
static func checked(
	reading: Pattern, counts: PackedByteArray, rules: RuleSet, rank_map: PackedByteArray
) -> Pattern:
	if reading == null or reading.type == Pattern.Type.PASS:
		return null
	var ranks: PackedByteArray = reading.counts()
	var classified: Classification = Classifier.classify(ranks, rules, rank_map)
	if not classified.is_valid() or not classified.pattern.same_reading(reading):
		return null
	var total: int = 0
	for rank: int in Ranks.COUNT:
		total += counts[rank] - ranks[rank]
	var supply: WildSupply = WildSupply.of(counts, rules)
	if total != 0:
		return null
	if supply == null:
		return classified.pattern if ranks == counts else null
	var printed: PackedByteArray = supply.fill(ranks)
	if printed != counts:
		return null
	classified.pattern.spend(printed)
	return classified.pattern


## Returns true when `a` sorts before `b` in strongest-first order.
static func stronger(a: Pattern, b: Pattern, rules: RuleSet) -> bool:
	var a_beats: bool = PlayComparator.beats(a, b, rules)
	if a_beats != PlayComparator.beats(b, a, rules):
		return a_beats
	if a.type != b.type:
		return a.type > b.type
	if a.key != b.key:
		return a.key > b.key
	for index: int in mini(a.kicker_ranks.size(), b.kicker_ranks.size()):
		if a.kicker_ranks[index] != b.kicker_ranks[index]:
			return a.kicker_ranks[index] > b.kicker_ranks[index]
	return false
