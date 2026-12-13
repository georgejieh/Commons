class_name SearchRanking
extends RefCounted
## One decision ranked by the native search: the seat's policy play first, then one play for
## each group of plays that differ only in their kickers, and a pass when following, with
## the deals each was rolled out on and the deals its side won. The native library deals the
## samples itself; the policy's play is never dropped and is outranked only by a margin.

const NATIVE_METHOD: String = "rank"
## The index of the policy's play in `plays`.
const POLICY: int = 0
## The protected index sent to the native search for none.
const NO_PLAY: int = -1

## The decision's position, as the search reads it.
var position: BotPosition
## The plays ranked: the policy's play, then one per kicker group in the order legal moves
## come, then a pass when following unless the policy passes.
var plays: Array[Pattern] = []
## Deals each play was rolled out on, in the order of `plays`.
var deals: PackedInt32Array = PackedInt32Array()
## Deals on which each play's side won, in the order of `plays`.
var wins: PackedInt32Array = PackedInt32Array()
## Share of the deals, in wins, by which another play must beat the policy's to stand above
## it; 0 lets any lead do.
var margin: float = 0.0

var _rules: PackedInt64Array
var _weights: PackedFloat64Array
var _encoded: PackedInt64Array
var _deal: PackedInt64Array


## Returns the plays the seat at `view` may make: the lean legal moves, as the search's
## rollouts consider them, and a pass when following.
static func plays_for(view: SeatView, legal: Array[Pattern]) -> Array[Pattern]:
	var found: Array[Pattern] = Bot.considered(legal).duplicate()
	if view.public.current_play != null:
		found.append(Pattern.pass_play())
	return found


## Returns `policy` followed by one play of each group of `moves` that differ only in their
## kickers: the one `scorer` scores highest, the earlier among equals. The policy's play
## stands for its own group.
static func grouped(
	moves: Array[Pattern], policy: Pattern, scorer: CandidateScorer
) -> Array[Pattern]:
	var found: Array[Pattern] = [policy]
	var slots: Dictionary[String, int] = {_group(policy): POLICY}
	for move: Pattern in moves:
		var key: String = _group(move)
		if not slots.has(key):
			slots[key] = found.size()
			found.append(move)
		elif (
			slots[key] != POLICY and scorer.score_play(move) > scorer.score_play(found[slots[key]])
		):
			found[slots[key]] = move
	return found


## The decision of the seat at `view` over its `legal` moves, read with `config`'s weights,
## seeded with its search seed and encoded for the native search. `outrank_margin` sets
## `margin`.
func _init(
	view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig, outrank_margin: float
) -> void:
	var scorer: CandidateScorer = CandidateScorer.new(
		view.own_counts, table, config.weights, config.type_bias
	)
	position = BotPosition.new(view, table, config, scorer)
	margin = outrank_margin
	var considered: Array[Pattern] = Bot.considered(legal)
	var policy: BotPlay = (
		LeadPolicy.choose(position, considered)
		if view.public.current_play == null
		else FollowPolicy.choose(position, considered)
	)
	plays = grouped(plays_for(view, legal), policy.pattern, scorer)
	_rules = SearchEncoding.rules(table)
	_weights = SearchEncoding.weights(config.weights)
	_encoded = SearchEncoding.position(position, plays)
	_deal = SearchEncoding.deal(position)


## Ranks the plays through `native`, the extension's NativeSearch object, with at most
## `budget` rollouts, `first` deals each in the first round and at least `keep` plays left
## after a halving, the policy's play never dropped. Returns false when the native search
## refuses the input or cannot deal.
func rank(native: Object, budget: int, first: int, keep: int) -> bool:
	var results: PackedInt32Array = _native_results(native, [budget, first, keep, POLICY])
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
## play dropped in a halving stands above one that outlasted it, and no play stands above
## the policy's unless it beats it by the margin. Shares compare only on the same deals, and
## a play dropped early has a share of fewer deals, so its share is noisier.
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
	for index: int in plays.size():
		if found[index] > found[POLICY] and not _outranks_policy(index):
			found[index] = found[POLICY]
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
		native, [first * plays.size(), first, plays.size(), NO_PLAY]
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


# The policy's play survives every halving, so a play with as many deals saw the same ones.
func _outranks_policy(index: int) -> bool:
	if deals[index] != deals[POLICY]:
		return false
	return BotSearchJob.clears_margin(wins[index] - wins[POLICY], deals[POLICY], margin)


# `halving` holds the budget, the first round's deals, the plays to keep and the protected
# play's index.
func _native_results(native: Object, halving: Array[int]) -> PackedInt32Array:
	return native.call(NATIVE_METHOD, _rules, _weights, _encoded, _deal, PackedInt64Array(halving))


static func _group(play: Pattern) -> String:
	return (
		"%d %d %d %d %d"
		% [
			play.type,
			play.main_rank,
			play.chain_length,
			1 if play.main_wild else 0,
			play.stand_ins()
		]
	)
