class_name HandDecomposer
extends RefCounted
## Finds the fewest plays that empty a hand, by depth-first search over chains. A lower
## score is better: fewer plays, then fewer low singles, then more group strength.
## Keep one instance per decision so candidates share the memo, and clear it for the next.
## Wild cards are a budget: a chain takes one per short rank and WildLeaf places the rest.

## Bit offset of the rank position in a memo key, above the packed counts.
const POSITION_SHIFT: int = 60
## Bit offset of the play count in a score; low singles and strength fill the bits below.
const HAND_SHIFT: int = 32
## Bit offset of the low-single count in a score, above the subtracted strength.
const LOW_SINGLE_SHIFT: int = 16
## Maximum strength a score holds; added back before the fields are read.
const STRENGTH_SPAN: int = 1 << LOW_SINGLE_SHIFT
## Mask for the low-single field once a score is shifted down to it.
const LOW_FIELD_MASK: int = (1 << (HAND_SHIFT - LOW_SINGLE_SHIFT)) - 1
## Score above any real one; the starting value of a minimum search.
const NO_SCORE: int = 1 << 56
## Bit offset of an airplane's first rank in its packed value, above its length.
const PLANE_LENGTH_SHIFT: int = 4
## Bits one airplane takes in the plane code that distinguishes memos.
const PLANE_CODE_SHIFT: int = 8
## Bit offset of the untaken wild cards in a memo code. The budget takes five bits because
## two wild ranks at the maximum deck copies can put sixteen in one hand.
const BUDGET_SHIFT: int = 40
## Bit offset of the hand's wild cards by printed rank in a memo code.
const OWN_SHIFT: int = 45
## Bits one rank takes in the packed count of natural cards a chain took.
const TAKE_BITS: int = 2
## Mask for one rank's take in the packed takes.
const TAKE_MASK: int = 3

var _rules: RuleSet
var _rank_map: PackedByteArray
var _cap: int
var _last: int
var _counts: PackedByteArray
# One memo per set of airplanes taken, because wings depend on them.
var _memos: Dictionary[int, Dictionary] = {}
var _stored: int = 0
var _planes: PackedInt32Array = PackedInt32Array()
var _leaf: DecompositionLeaf
# Wild cards not yet taken by a chain, and every wild card in the hand.
var _budget: int = 0
var _wilds: int = 0
var _own: PackedByteArray = PackedByteArray()
# The hand's wild cards by printed rank, packed, so hands differing only there get separate memos.
var _own_code: int = 0
# Places spare wild cards at a leaf; created when a hand holds any.
var _wild_leaf: WildLeaf = null


func _init(rules: RuleSet, rank_map: PackedByteArray, memo_cap: int) -> void:
	_rules = rules
	_rank_map = rank_map
	_cap = memo_cap
	_last = rules.last_chain_rank()
	_leaf = DecompositionLeaf.new(rules, rank_map)


## Returns the play count stored in a score. Strength can borrow from the higher fields, so
## STRENGTH_SPAN is added back before shifting.
static func hands_in(score_value: int) -> int:
	return (score_value + STRENGTH_SPAN - 1) >> HAND_SHIFT


## Returns the low-single count stored in a score.
static func low_singles_in(score_value: int) -> int:
	return ((score_value + STRENGTH_SPAN - 1) >> LOW_SINGLE_SHIFT) & LOW_FIELD_MASK


## Clears the memo so the decomposer can serve the next decision.
func clear() -> void:
	_memos.clear()
	_stored = 0


## Returns the number of memoized positions; never above the cap.
func memo_size() -> int:
	return _stored


## Returns the hand's score, without building its groups.
func score(counts: PackedByteArray) -> int:
	_counts = counts.duplicate()
	_planes.clear()
	_split_wilds()
	return _search(0, CountKey.encode(_counts), 0)


func _split_wilds() -> void:
	_own = PackedByteArray()
	_own.resize(Ranks.COUNT)
	_wilds = 0
	_own_code = 0
	for rank: int in _rules.wild_ranks():
		# A wild rank with no cards still takes its place in the code, so the memo
		# distinguishes one wild rank's cards from the other's.
		_own_code = (_own_code << CountKey.BITS_PER_RANK) | _counts[rank]
		if _counts[rank] == 0:
			continue
		_own[rank] = _counts[rank]
		_wilds += _counts[rank]
		_counts[rank] = 0
	_budget = _wilds
	_wild_leaf = WildLeaf.new(_leaf, _own) if _wilds > 0 else null


## Returns the hand's best split into plays, found by the same search as `score`.
func decompose(counts: PackedByteArray) -> Decomposition:
	var low_singles: int = low_singles_in(score(counts))
	var groups: Array[Pattern] = []
	_walk(0, CountKey.encode(_counts), 0, groups)
	return Decomposition.new(groups, low_singles)


func _search(position: int, key: int, plane_code: int) -> int:
	while position <= _last and _counts[position] == 0:
		position += 1
	var memo_key: int = key | (position << POSITION_SHIFT)
	var memo_code: int = plane_code
	if _wilds > 0:
		memo_code |= (_budget << BUDGET_SHIFT) | (_own_code << OWN_SHIFT)
	if not _memos.has(memo_code):
		_memos[memo_code] = {}
	var memo: Dictionary = _memos[memo_code]
	if memo.has(memo_key):
		return memo[memo_key]
	var best: int
	if position > _last:
		best = _leaf.read(_leaf_counts(), _planes).score
	else:
		best = mini(_search(position + 1, key, plane_code), _chains_at(position, key, plane_code))
	if _stored < _cap:
		memo[memo_key] = best
		_stored += 1
	return best


func _leaf_counts() -> PackedByteArray:
	if _budget == 0:
		return _counts
	return _wild_leaf.placed(_counts, _planes, _budget, _budget == _wilds)


func _chains_at(start: int, key: int, plane_code: int) -> int:
	var best: int = NO_SCORE
	for width: int in range(Pattern.SINGLE_WIDTH, Pattern.TRIO_WIDTH + 1):
		var length: int = 0
		var minimum: int = _minimum_length(width)
		var chain_key: int = key
		var takes: int = 0
		var budget: int = _budget
		# A chain may take one wild card per rank where it falls one short.
		while (
			start + length <= _last
			and (
				_counts[start + length] >= width
				or (_budget > 0 and _counts[start + length] + 1 == width)
			)
		):
			var take: int = mini(width, _counts[start + length])
			_counts[start + length] -= take
			_budget -= width - take
			takes |= take << (length * TAKE_BITS)
			chain_key -= take << ((start + length) * CountKey.BITS_PER_RANK)
			length += 1
			if length >= minimum:
				best = mini(best, _after_chain(start, length, width, chain_key, plane_code))
		_restore(start, length, takes)
		_budget = budget
	return best


func _restore(start: int, length: int, takes: int) -> void:
	for offset: int in length:
		_counts[start + offset] += (takes >> (offset * TAKE_BITS)) & TAKE_MASK


func _after_chain(start: int, length: int, width: int, key: int, plane_code: int) -> int:
	var chain: int = (1 << HAND_SHIFT) - _rank_map[start]
	if width != Pattern.TRIO_WIDTH:
		return chain + _search(start, key, plane_code)
	_planes.append((start << PLANE_LENGTH_SHIFT) | length)
	var rest: int = _search(start, key, _code_with(plane_code))
	_planes.resize(_planes.size() - 1)
	return chain + rest


func _minimum_length(width: int) -> int:
	match width:
		Pattern.SINGLE_WIDTH:
			return _rules.min_straight_length()
		Pattern.PAIR_WIDTH:
			return _rules.min_pair_chain_length()
	return _rules.min_airplane_length()


func _code_with(plane_code: int) -> int:
	return (plane_code << PLANE_CODE_SHIFT) | _planes[-1]


func _walk(position: int, key: int, plane_code: int, groups: Array[Pattern]) -> void:
	var target: int = _search(position, key, plane_code)
	while position <= _last and _counts[position] == 0:
		position += 1
	if position > _last:
		groups.append_array(_leaf.groups(_leaf_counts(), _planes))
	elif _search(position + 1, key, plane_code) == target:
		_walk(position + 1, key, plane_code, groups)
	else:
		_walk_chain(position, key, plane_code, target, groups)


func _walk_chain(
	start: int, key: int, plane_code: int, target: int, groups: Array[Pattern]
) -> void:
	for width: int in range(Pattern.SINGLE_WIDTH, Pattern.TRIO_WIDTH + 1):
		var length: int = 0
		var chain_key: int = key
		var takes: int = 0
		var budget: int = _budget
		# Repeats the chain walk of _chains_at instead of calling it per rank: this is the
		# innermost loop.
		while (
			start + length <= _last
			and (
				_counts[start + length] >= width
				or (_budget > 0 and _counts[start + length] + 1 == width)
			)
		):
			var take: int = mini(width, _counts[start + length])
			_counts[start + length] -= take
			_budget -= width - take
			takes |= take << (length * TAKE_BITS)
			chain_key -= take << ((start + length) * CountKey.BITS_PER_RANK)
			length += 1
			if length < _minimum_length(width):
				continue
			if _after_chain(start, length, width, chain_key, plane_code) == target:
				_keep_chain(start, length, width, chain_key, plane_code, groups)
				return
		_restore(start, length, takes)
		_budget = budget


func _keep_chain(
	start: int, length: int, width: int, key: int, plane_code: int, groups: Array[Pattern]
) -> void:
	if width == Pattern.TRIO_WIDTH:
		_planes.append((start << PLANE_LENGTH_SHIFT) | length)
		_walk(start, key, _code_with(plane_code), groups)
		return
	var type: Pattern.Type = Pattern.Type.STRAIGHT
	if width == Pattern.PAIR_WIDTH:
		type = Pattern.Type.PAIR_CHAIN
	var kickers: PackedByteArray = PackedByteArray()
	groups.append(Pattern.new(type, start, length, length * width, kickers, _rank_map[start]))
	_walk(start, key, plane_code, groups)
