class_name SearchRanking
extends RefCounted
## One decision ranked by the native search: every play the seat considers, a pass among them
## when following, with the deals each was rolled out on and the deals its side won. The
## native library deals the samples itself.

const NATIVE_METHOD: String = "rank"

## The decision's position, as the search reads it.
var position: BotPosition
## Every play the seat considers, in the order legal moves come; a pass last when following.
var plays: Array[Pattern] = []
## Deals each play was rolled out on, in the order of `plays`.
var deals: PackedInt32Array = PackedInt32Array()
## Deals on which each play's side won, in the order of `plays`.
var wins: PackedInt32Array = PackedInt32Array()

var _rules: PackedInt64Array
var _weights: PackedFloat64Array
var _encoded: PackedInt64Array
var _deal: PackedInt64Array


## Returns the plays the seat at `view` chooses from: the lean legal moves, as the search's
## rollouts consider them, and a pass when following.
static func plays_for(view: SeatView, legal: Array[Pattern]) -> Array[Pattern]:
	var found: Array[Pattern] = Bot.considered(legal).duplicate()
	if view.public.current_play != null:
		found.append(Pattern.pass_play())
	return found


## The decision of the seat at `view` over `chosen_from`, read with `config`'s weights,
## seeded with its search seed and encoded for the native search.
func _init(view: SeatView, chosen_from: Array[Pattern], table: BotTable, config: BotConfig) -> void:
	var scorer: CandidateScorer = CandidateScorer.new(
		view.own_counts, table, config.weights, config.type_bias
	)
	position = BotPosition.new(view, table, config, scorer)
	plays = chosen_from
	_rules = SearchEncoding.rules(table)
	_weights = SearchEncoding.weights(config.weights)
	_encoded = SearchEncoding.position(position, plays)
	_deal = SearchEncoding.deal(position)


## Ranks the plays through `native`, the extension's NativeSearch object, with at most
## `budget` rollouts, `first` deals each in the first round and at least `keep` plays left
## after a halving. Returns false when the native search refuses the input or cannot deal.
func rank(native: Object, budget: int, first: int, keep: int) -> bool:
	var results: PackedInt32Array = _native_results(native, budget, first, keep)
	if results.size() != 2 * plays.size():
		return false
	deals.resize(plays.size())
	wins.resize(plays.size())
	for index: int in plays.size():
		deals[index] = results[2 * index]
		wins[index] = results[2 * index + 1]
	return true


## Returns each play's share of won deals, 0 for a play never rolled out.
func shares() -> PackedFloat64Array:
	var found: PackedFloat64Array = PackedFloat64Array()
	for index: int in plays.size():
		found.append(float(wins[index]) / deals[index] if deals[index] > 0 else 0.0)
	return found


## Returns each play's win estimate: its share of won deals, lowered where needed so that no
## play dropped in a halving stands above one that outlasted it. Shares compare only on the
## same deals, and a play dropped early has a share of fewer deals, so its share is noisier.
func estimates() -> PackedFloat64Array:
	var found: PackedFloat64Array = shares()
	var by_deals: Array[int] = []
	for index: int in plays.size():
		by_deals.append(index)
	by_deals.sort_custom(func(a: int, b: int) -> bool: return deals[a] > deals[b])
	var cap: float = INF
	var start: int = 0
	while start < by_deals.size():
		var end: int = start
		var lowest: float = INF
		while end < by_deals.size() and deals[by_deals[end]] == deals[by_deals[start]]:
			var index: int = by_deals[end]
			found[index] = minf(found[index], cap)
			lowest = minf(lowest, found[index])
			end += 1
		cap = lowest
		start = end
	return found


## Returns the indexes of the plays from the best estimate to the worst; among equals, the
## play rolled out on more deals comes first, then the earlier.
func order() -> Array[int]:
	var found: PackedFloat64Array = estimates()
	var ranked: Array[int] = []
	for index: int in plays.size():
		ranked.append(index)
	ranked.sort_custom(
		func(a: int, b: int) -> bool:
			if found[a] != found[b]:
				return found[a] > found[b]
			if deals[a] != deals[b]:
				return deals[a] > deals[b]
			return a < b
	)
	return ranked


## Returns the index of the play with the best share of won deals, read as `order` reads
## estimates.
func best_share() -> int:
	var found: PackedFloat64Array = shares()
	var best: int = 0
	for index: int in found.size():
		if (
			found[index] > found[best]
			or (found[index] == found[best] and deals[index] > deals[best])
		):
			best = index
	return best


## Returns the rollouts the ranking played.
func rollouts() -> int:
	var total: int = 0
	for count: int in deals:
		total += count
	return total


## Returns true when a ranking of one round of `first` deals gives each play the results
## ExpertSearch.roll gives on the deals ExpertSearch.deal_unseen deals.
func first_round_agrees(native: Object, first: int) -> bool:
	var results: PackedInt32Array = _native_results(
		native, first * plays.size(), first, plays.size()
	)
	if results.size() != 2 * plays.size():
		return false
	var expected: PackedInt32Array = PackedInt32Array()
	expected.resize(2 * plays.size())
	for sample: int in first:
		var hands: Array[PackedByteArray] = ExpertSearch.deal_unseen(position, sample)
		if hands.is_empty():
			return false
		for index: int in plays.size():
			expected[2 * index] += 1
			expected[2 * index + 1] += ExpertSearch.roll(
				position, hands, plays[index], BotBudget.unlimited()
			)
	return expected == results


func _native_results(native: Object, budget: int, first: int, keep: int) -> PackedInt32Array:
	var halving: PackedInt64Array = PackedInt64Array([budget, first, keep])
	return native.call(NATIVE_METHOD, _rules, _weights, _encoded, _deal, halving)
