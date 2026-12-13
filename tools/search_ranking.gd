class_name SearchRanking
extends RefCounted
## One decision ranked by the native search: the seat's policy play first, then one play for
## each group of plays that differ only in their kickers, and a pass when following, with
## the deals each was rolled out on and the deals its side won. The native library deals the
## samples itself; the policy's play is never dropped and is outranked only by a margin.

const NATIVE_METHOD: String = "rank"
const INFERRED_METHOD: String = "rank_inferred"
const DEALS_METHOD: String = "deals"
const PLAYED_METHOD: String = "last_deals"
const ROOMS_METHOD: String = "last_rooms"
const COST_METHOD: String = "last_cost"
const ROOMS_ON_METHOD: String = "rooms"
## Inference settings that deal the unseen cards uniformly: candidate deals per deal kept,
## the factor for a past decision the policy would have passed or played otherwise, the
## factor for one where it would have played another play, the most deals kept (0 for no
## limit) and the share of the best weight below which a replay stops (0 for none).
const NO_INFERENCE: Array[float] = [0.0, 1.0, 1.0, 0.0, 0.0]
## Integers per play the native search returns for rooms: room, landlord above, partner above.
const ROOM_PARTS: int = 3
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
## Deals on which each play leaves room for a peasant's side, in the order of `plays`; zeros
## for the landlord. Filled by `rank_inferred`.
var room_deals: PackedInt32Array = PackedInt32Array()
## Candidate deals the ranking replayed to weigh them, after `rank_inferred`.
var replays: int = 0
## Past decisions those replays asked the rollout policy about, after `rank_inferred`.
var replayed_decisions: int = 0
## Replays stopped below the cutoff, after `rank_inferred`.
var stopped: int = 0
## Rollouts the ranking played, a play given a deal again not being rolled out again, after
## `rank_inferred`.
var played_rollouts: int = 0

var _seat_biases: Array[PackedFloat32Array] = []
var _seat_leads: Array[PackedFloat32Array] = []
var _rules: PackedInt64Array
var _weights: PackedFloat64Array
var _encoded: PackedInt64Array
var _deal: PackedInt64Array
var _history: PackedInt64Array = PackedInt64Array()


## Returns the plays the seat at `view` may make: the lean legal moves, as the search's
## rollouts consider them, and a pass when following.
static func plays_for(view: SeatView, legal: Array[Pattern]) -> Array[Pattern]:
	var found: Array[Pattern] = Bot.considered(legal).duplicate()
	if view.public.current_play != null:
		found.append(Pattern.pass_play())
	return found


## Returns true when `inference` (as NO_INFERENCE lays it out) draws deals by weight rather
## than dealing them uniformly.
static func infers(inference: PackedFloat64Array) -> bool:
	return inference[0] > 1.0 and (inference[1] < 1.0 or inference[2] < 1.0)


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
## `margin`. `seat_biases`, one row per seat indexed by Pattern.Type or empty for none, is
## the bonus each seat adds to the plays it scores in the rollouts, and `seat_leads`, laid out
## the same way, each seat's liking for the hand types it leads; both hold in the replay that
## weighs dealt worlds too unless `biased_replay` is false.
func _init(
	view: SeatView,
	legal: Array[Pattern],
	table: BotTable,
	config: BotConfig,
	outrank_margin: float,
	seat_biases: Array[PackedFloat32Array] = [],
	biased_replay: bool = true,
	seat_leads: Array[PackedFloat32Array] = []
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
	_seat_biases = seat_biases
	_seat_leads = seat_leads
	_weights.append_array(_habit_tables(seat_biases, seat_leads, biased_replay))
	_encoded = SearchEncoding.position(position, plays)
	_deal = SearchEncoding.deal(position)


## Ranks the plays through `native`, the extension's NativeSearch object, with at most
## `budget` rollouts, `first` deals each in the first round and at least `keep` plays left
## after a halving, the policy's play never dropped. Returns false when the native search
## refuses the input or cannot deal.
func rank(native: Object, budget: int, first: int, keep: int) -> bool:
	return _read(_native_results(native, [budget, first, keep, POLICY]))


## Ranks as `rank` does, on deals the native search draws by how well they explain the
## plays so far under `inference` (as NO_INFERENCE lays it out).
func rank_inferred(
	native: Object, budget: int, first: int, keep: int, inference: PackedFloat64Array
) -> bool:
	var results: PackedInt32Array = native.call(
		INFERRED_METHOD,
		_rules,
		_weights,
		_encoded,
		_deal_and_history(),
		PackedInt64Array([budget, first, keep, POLICY]),
		inference
	)
	if not _read(results):
		return false
	var room_parts: PackedInt32Array = native.call(ROOMS_METHOD)
	var cost: PackedInt32Array = native.call(COST_METHOD)
	room_deals.resize(plays.size())
	for index: int in plays.size():
		room_deals[index] = room_parts[ROOM_PARTS * index]
	replays = cost[0]
	replayed_decisions = cost[1]
	stopped = cost[2]
	played_rollouts = cost[3]
	return true


## Returns each play's room after `rank_inferred`: the share of its deals on which it leaves
## room for a peasant's side, 0 for a play never rolled out.
func rooms() -> PackedFloat64Array:
	var found: PackedFloat64Array = PackedFloat64Array()
	for index: int in plays.size():
		found.append(float(room_deals[index]) / deals[index] if deals[index] > 0 else 0.0)
	return found


## Returns true for each play, through `native`, when it leaves room for a peasant's side
## on the hands `truth` (one per seat, per-rank counts).
func rooms_on(native: Object, truth: Array[PackedByteArray]) -> Array[bool]:
	var hands: PackedByteArray = PackedByteArray()
	for hand: PackedByteArray in truth:
		hands.append_array(hand)
	var flags: PackedByteArray = native.call(ROOMS_ON_METHOD, _rules, _weights, _encoded, hands)
	var found: Array[bool] = []
	for index: int in plays.size():
		found.append(flags.size() == ROOM_PARTS * plays.size() and flags[ROOM_PARTS * index] == 1)
	return found


## Returns the `count` deals a ranking of `count` deals under `inference` plays, each three
## hands of per-rank counts in seat order; empty when the native search refuses the input.
func worlds(native: Object, inference: PackedFloat64Array, count: int) -> PackedByteArray:
	return native.call(
		DEALS_METHOD, _rules, _weights, _encoded, _deal_and_history(), inference, count
	)


## Returns the deals the last `rank_inferred` through `native` played, as `worlds` lays them
## out.
static func played_worlds(native: Object) -> PackedByteArray:
	return native.call(PLAYED_METHOD)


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


## Returns true when `first_round_agrees` can check the ranking: GDScript has no lead habit,
## so a ranking whose rollouts give a seat one cannot be checked.
func is_checkable() -> bool:
	return _seat_leads.is_empty()


## Returns true when a ranking of one round of `first` deals gives each play the results
## ExpertSearch.roll gives on the deals ExpertSearch.deal_unseen deals, or with seat biases,
## those of GDScript rollouts in which each seat plays with its bias.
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
			expected[2 * index + 1] += _roll(hands, plays[index])
	return expected == results


# The result of one rollout of `play` on `hands`, each seat playing with its bias.
func _roll(hands: Array[PackedByteArray], play: Pattern) -> int:
	if _seat_biases.is_empty():
		return ExpertSearch.roll(position, hands, play, BotBudget.unlimited())
	return RecordedRollout.played(position, hands, play, _seat_biases).result(position)


# Reads two integers per play, the deals and the wins; false when there are not as many.
func _read(results: PackedInt32Array) -> bool:
	if results.size() != 2 * plays.size():
		return false
	deals.resize(plays.size())
	wins.resize(plays.size())
	for index: int in plays.size():
		deals[index] = results[2 * index]
		wins[index] = results[2 * index + 1]
	return true


func _deal_and_history() -> PackedInt64Array:
	if _history.is_empty():
		_history = SearchEncoding.history(position.view.public)
	var values: PackedInt64Array = _deal.duplicate()
	values.append_array(_history)
	return values


# The policy's play survives every halving, so a play with as many deals saw the same ones.
func _outranks_policy(index: int) -> bool:
	if deals[index] != deals[POLICY]:
		return false
	return BotSearchJob.clears_margin(wins[index] - wins[POLICY], deals[POLICY], margin)


# `halving` holds the budget, the first round's deals, the plays to keep and the protected
# play's index.
func _native_results(native: Object, halving: Array[int]) -> PackedInt32Array:
	return native.call(NATIVE_METHOD, _rules, _weights, _encoded, _deal, PackedInt64Array(halving))


# The tables the weights end with: none without habits, the bonuses for the rollouts and,
# when they differ, for the replay, and with lead likings all four.
static func _habit_tables(
	seat_biases: Array[PackedFloat32Array],
	seat_leads: Array[PackedFloat32Array],
	biased_replay: bool
) -> PackedFloat64Array:
	var values: PackedFloat64Array = PackedFloat64Array()
	if seat_biases.is_empty() and seat_leads.is_empty():
		return values
	var no_rows: Array[PackedFloat32Array] = []
	var none: PackedFloat64Array = SearchEncoding.type_biases(no_rows)
	var biases: PackedFloat64Array = SearchEncoding.type_biases(seat_biases)
	values.append_array(biases)
	if seat_leads.is_empty():
		if not biased_replay:
			values.append_array(none)
		return values
	values.append_array(biases if biased_replay else none)
	var leads: PackedFloat64Array = SearchEncoding.type_biases(seat_leads)
	values.append_array(leads)
	values.append_array(leads if biased_replay else none)
	return values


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
