class_name SearchStylePlayer
extends RefCounted
## Decides side A's plays for a SearchStrengthMatch by ranking every play through the native
## search and letting a SearchStyle choose from the ranking, and tallies how A played: its
## plays by hand type, the cost of each ranking, how the choice relates to the ranking and,
## as a peasant, whether the play taken left room for its side.

## Separates the choice's roll from the other rolls made at the same decision.
const CHOICE_SALT: int = 0x5ea4c4
## Bit offset of the history length in a decision's roll seed, as BotPosition.roll_for has it.
const HISTORY_SHIFT: int = 8
const USEC_PER_MSEC: float = 1000.0

## The villager that chooses.
var style: SearchStyle
## Most rollouts per ranking.
var budget: int
## Deals per play in a ranking's first round.
var first: int
## Fewest plays left after a halving.
var keep: int
## Share of the deals, in wins, by which a play must beat the policy's to outrank it.
var margin: float
## How the ranking deals the unseen cards, as SearchRanking.NO_INFERENCE lays it out.
var inference: PackedFloat64Array
## How close the deals the rankings played are to the true hands, uniform and, when
## inference is on, inferred, on the same decisions.
var accuracy: SearchHandAccuracy = SearchHandAccuracy.new()
## Decisions ranked.
var ranked: int = 0
## Milliseconds per ranked decision in GDScript: the plays, the position and the encoding.
var prep_ms: PackedFloat64Array = PackedFloat64Array()
## Milliseconds per ranked decision in the native call.
var native_ms: PackedFloat64Array = PackedFloat64Array()
## Deals given to the plays per ranked decision, a deal given twice counted twice.
var rollouts: PackedInt32Array = PackedInt32Array()
## Rollouts played per ranked decision; a play given a deal again is not rolled out again.
var played_rollouts: PackedInt32Array = PackedInt32Array()
## Candidate deals replayed per ranked decision to weigh them.
var replays: PackedInt32Array = PackedInt32Array()
## Past decisions those replays asked the rollout policy about, per ranked decision.
var replayed_decisions: PackedInt32Array = PackedInt32Array()
## Replays stopped below the cutoff per ranked decision.
var stopped: PackedInt32Array = PackedInt32Array()
## Ranked decisions as a peasant.
var peasant_ranked: int = 0
## Ranked peasant decisions whose play taken leaves room for the side on the true hands.
var room_true: int = 0
## Sum over ranked peasant decisions of the room the ranking gave the play taken.
var room_estimate_sum: float = 0.0
## Lean legal plays per ranked decision on the lead, before kicker variants are grouped.
var lead_legal: PackedInt32Array = PackedInt32Array()
## Lean legal plays per ranked decision when following, the pass included, before grouping.
var follow_legal: PackedInt32Array = PackedInt32Array()
## Plays ranked per ranked decision on the lead, one per kicker group.
var lead_plays: PackedInt32Array = PackedInt32Array()
## Plays ranked per ranked decision when following, one per kicker group and the pass.
var follow_plays: PackedInt32Array = PackedInt32Array()
## A's plays by Pattern.Type over its decisions with more than one play.
var type_counts: PackedInt32Array = PackedInt32Array()
## Ranked decisions whose play taken is the one with the best estimate.
var top_taken: int = 0
## Ranked decisions whose play taken is the policy's own.
var policy_taken: int = 0
## Ranked decisions where the best share of won deals belongs to a play dropped before the
## last round, which the estimates lower below the plays that outlasted it.
var top_dropped: int = 0
## Ranked decisions where the play with the best estimate is the one a stock Expert plays.
var expert_same: int = 0
## Ranked leads on which the villager was offered a play of a type it likes.
var liked_offered: int = 0
## Ranked leads on which it was offered a liked play and took one.
var liked_taken: int = 0
## Ranked decisions also checked against ExpertSearch.roll.
var checked: int = 0
## Checked decisions whose first round differs from ExpertSearch.roll.
var differences: int = 0
## Decisions the native search could not rank.
var refused: int = 0
## Side B's habit and how the rankings model it.
var habits: SearchHabits = SearchHabits.new()

var _native: Object
var _expert: Callable
var _check_left: int


## Returns the peasant seat the villager under test holds on the deal of `deal_seed` when a
## partner villager holds the other: the seat after the landlord on even deals, the one
## before it on odd deals.
static func tested_seat(deal_seed: int) -> int:
	return (SearchStrengthMatch.LANDLORD + 1 + posmod(deal_seed, 2)) % Seats.COUNT


## `native` is the extension's NativeSearch object; `halving` holds the budget, the first
## round's deals and the plays kept; `outrank_margin` sets `margin` and `dealing` sets
## `inference`. `expert` returns a stock Expert's play for the same arguments as
## SearchStrengthMatch.decide_a, or is not valid to leave `expert_same` at 0. The first
## `check` ranked decisions whose rollouts give no seat a lead habit are also compared with
## ExpertSearch.roll.
func _init(
	native: Object,
	villager: SearchStyle,
	halving: Vector3i,
	outrank_margin: float,
	dealing: PackedFloat64Array,
	expert: Callable,
	check: int
) -> void:
	_native = native
	style = villager
	budget = halving.x
	first = halving.y
	keep = halving.z
	margin = outrank_margin
	inference = dealing
	_expert = expert
	_check_left = check
	type_counts.resize(Pattern.Type.size())


## Returns the play the villager makes for the seat to act, as SearchStrengthMatch.decide_a
## asks.
func decide(round_state: RoundState, table: SeatRules, config: BotConfig) -> BotPlay:
	var seat: int = round_state.seat_to_act()
	var view: SeatView = round_state.view_for(seat)
	var started: int = Time.get_ticks_usec()
	var legal: Array[Pattern] = round_state.legal_moves()
	var plays: Array[Pattern] = SearchRanking.plays_for(view, legal)
	if plays.size() == 1:
		return BotPlay.new(plays[0])
	var hand_size: int = view.public.remaining[seat]
	var stream: RandomStream = RandomStream.new(_roll_seed(view, config))
	var going_out: bool = plays.any(
		func(play: Pattern) -> bool: return play.card_count == hand_size
	)
	if going_out:
		var none: PackedFloat64Array = PackedFloat64Array()
		none.resize(plays.size())
		return _taken(plays[style.choose(plays, none, none, hand_size, stream)])
	var bot_table: BotTable = BotTable.of_seat(table, seat)
	var ranking: SearchRanking = SearchRanking.new(
		view,
		legal,
		bot_table,
		config,
		margin,
		habits.model_rows(seat, view.public.landlord),
		habits.in_replay(),
		habits.model_lead_rows(seat, view.public.landlord)
	)
	if ranking.plays.size() == 1:
		return _taken(ranking.plays[0])
	var call_started: int = Time.get_ticks_usec()
	if not ranking.rank_inferred(_native, budget, first, keep, inference):
		refused += 1
		return _taken(ranking.plays[SearchRanking.POLICY])
	var finished: int = Time.get_ticks_usec()
	_measure(ranking, round_state)
	var order: Array[int] = ranking.order()
	var chosen: int = order[style.choose(
		_in_order(ranking.plays, order),
		_in(ranking.estimates(), order),
		_in(ranking.rooms(), order),
		hand_size,
		stream
	)]
	_tally(ranking, order, chosen, plays.size())
	_tally_room(ranking, chosen, round_state)
	prep_ms.append((call_started - started) / USEC_PER_MSEC)
	native_ms.append((finished - call_started) / USEC_PER_MSEC)
	if _expert.is_valid():
		var expert_play: BotPlay = _expert.call(round_state, table, config)
		if expert_play.pattern.equals(ranking.plays[order[0]]):
			expert_same += 1
	if _check_left > 0 and ranking.is_checkable():
		_check(ranking)
	return _taken(ranking.plays[chosen])


## Returns each hand type's share of A's plays, indexed by Pattern.Type.
func type_shares() -> PackedFloat64Array:
	var total: int = 0
	for count: int in type_counts:
		total += count
	var shares: PackedFloat64Array = PackedFloat64Array()
	for count: int in type_counts:
		shares.append(float(count) / total if total > 0 else 0.0)
	return shares


# `legal_count` is the plays offered before kicker variants were grouped.
func _tally(ranking: SearchRanking, order: Array[int], chosen: int, legal_count: int) -> void:
	ranked += 1
	rollouts.append(ranking.rollouts())
	played_rollouts.append(ranking.played_rollouts)
	replays.append(ranking.replays)
	replayed_decisions.append(ranking.replayed_decisions)
	stopped.append(ranking.stopped)
	if ranking.position.view.public.current_play == null:
		lead_legal.append(legal_count)
		lead_plays.append(ranking.plays.size())
		if ranking.plays.any(style.likes):
			liked_offered += 1
			if style.likes(ranking.plays[chosen]):
				liked_taken += 1
	else:
		follow_legal.append(legal_count)
		follow_plays.append(ranking.plays.size())
	if chosen == order[0]:
		top_taken += 1
	if chosen == SearchRanking.POLICY:
		policy_taken += 1
	var most: int = Array(ranking.deals).max()
	if ranking.deals[ranking.best_share()] < most:
		top_dropped += 1


# For a peasant, whether the play taken leaves room on the true hands and the room the
# ranking gave it.
func _tally_room(ranking: SearchRanking, chosen: int, round_state: RoundState) -> void:
	var public: PublicView = ranking.position.view.public
	if ranking.position.view.seat == public.landlord:
		return
	peasant_ranked += 1
	room_estimate_sum += ranking.rooms()[chosen]
	if ranking.rooms_on(_native, _truth(round_state))[chosen]:
		room_true += 1


# Adds the distance of the deals the ranking played from the true hands to `accuracy`, and
# when they were drawn by inference, that of the deals a uniform ranking would have played.
func _measure(ranking: SearchRanking, round_state: RoundState) -> void:
	var count: int = ranking.deals[SearchRanking.POLICY]
	if count == 0:
		return
	var truth: Array[PackedByteArray] = _truth(round_state)
	var view: SeatView = ranking.position.view
	var played: PackedByteArray = SearchRanking.played_worlds(_native)
	if not SearchRanking.infers(inference):
		accuracy.add(view, truth, played, false)
		return
	var uniform: PackedFloat64Array = PackedFloat64Array(SearchRanking.NO_INFERENCE)
	accuracy.add(view, truth, ranking.worlds(_native, uniform, count), false)
	accuracy.add(view, truth, played, true)


func _taken(play: Pattern) -> BotPlay:
	type_counts[play.type] += 1
	return BotPlay.new(play)


func _check(ranking: SearchRanking) -> void:
	_check_left -= 1
	checked += 1
	if not ranking.first_round_agrees(_native, first):
		differences += 1
		printerr("ranked decision %d: native first round differs from ExpertSearch.roll" % checked)


static func _roll_seed(view: SeatView, config: BotConfig) -> int:
	var state: int = (
		CountKey.encode(view.own_counts) ^ (view.public.history.size() << HISTORY_SHIFT)
	)
	return config.search_seed ^ state ^ CHOICE_SALT


static func _in_order(plays: Array[Pattern], order: Array[int]) -> Array[Pattern]:
	var found: Array[Pattern] = []
	for index: int in order:
		found.append(plays[index])
	return found


static func _in(values: PackedFloat64Array, order: Array[int]) -> PackedFloat64Array:
	var found: PackedFloat64Array = PackedFloat64Array()
	for index: int in order:
		found.append(values[index])
	return found


static func _truth(round_state: RoundState) -> Array[PackedByteArray]:
	var truth: Array[PackedByteArray] = []
	for seat: int in Seats.COUNT:
		truth.append(round_state.view_for(seat).own_counts)
	return truth
