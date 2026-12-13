class_name CandidateScorer
extends RefCounted
## Scores a candidate play by the hand it leaves: the sum of group values minus a penalty
## per round still needed. One instance serves one decision; a caller may pass a shared
## decomposer so its memo is reused.

# Bonus per Pattern.Type added to every play's score. Empty for none.
var _bias: PackedFloat32Array = PackedFloat32Array()
var _counts: PackedByteArray
var _weights: BotWeights
var _rank_map: PackedByteArray
var _decomposer: HandDecomposer
var _scores: Dictionary[Pattern, float] = {}


func _init(
	counts: PackedByteArray,
	table: BotTable,
	weights: BotWeights,
	bias: PackedFloat32Array = PackedFloat32Array(),
	decomposer: HandDecomposer = null
) -> void:
	_bias = bias
	_counts = counts
	_weights = weights
	_rank_map = table.rank_map
	_decomposer = decomposer
	if _decomposer == null:
		_decomposer = HandDecomposer.new(table.rules, table.rank_map, weights.memo_cap)


## Returns the score of `move`, cached for the decision.
func score_play(move: Pattern) -> float:
	if _scores.has(move):
		return _scores[move]
	var bonus: float = 0.0 if _bias.is_empty() else _bias[move.type]
	var value: float = _score_play(move) + bonus
	_scores[move] = value
	return value


func _score_play(move: Pattern) -> float:
	var left: PackedByteArray = _counts.duplicate()
	var used: PackedByteArray = move.spent_counts()
	var cards_left: int = 0
	for rank: int in Ranks.COUNT:
		left[rank] -= used[rank]
		cards_left += left[rank]
	if cards_left == 0:
		return _weights.win_value
	return _hand_value(left, 0)


## Returns the score of passing: the current hand plus one more round.
func score_pass() -> float:
	return _hand_value(_counts, 1)


## Returns the hand's best split into plays, using the same decomposer as the scores.
func decompose_own_hand() -> Decomposition:
	return _decomposer.decompose(_counts)


func _hand_value(counts: PackedByteArray, extra_rounds: int) -> float:
	var groups: Array[Pattern] = _decomposer.decompose(counts).groups
	var value: float = 0.0
	for group: Pattern in groups:
		value += _group_value(group)
	return value - _weights.round_penalty * (groups.size() + extra_rounds)


# A group is worth its highest card in the seat's rank order. A chain's last card is not
# always the highest: under a reversed order a Straight's first card is.
func _group_value(group: Pattern) -> float:
	var top: int = _rank_map[group.main_rank]
	for offset: int in range(1, group.chain_length):
		top = maxi(top, _rank_map[group.main_rank + offset])
	return top - _weights.rank_offset + _weights.type_bonus[group.type]
