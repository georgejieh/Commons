class_name SearchStylePlayer
extends RefCounted
## Decides side A's plays for a SearchStrengthMatch as the game decides a villager's, through
## PlayRanking and PlayChoice with the ranking made by the native search on PlayRanker's
## arguments, and tallies how A played: its plays by hand type, the cost of each ranking, how
## the choice relates to the ranking and, as a peasant, whether the play taken left room for
## its side.

const USEC_PER_MSEC: float = 1000.0
const _RANK: StringName = &"rank_inferred"
const _UNIFORM_RANK: StringName = &"rank"
const _ROOMS: StringName = &"last_rooms"
const _COST: StringName = &"last_cost"
const _PLAYED: StringName = &"last_deals"
const _DEALS: StringName = &"deals"
const _ROOMS_ON: StringName = &"rooms"
## Integers per play the native search returns for rooms.
const ROOM_PARTS: int = 3
## The protected index sent to the native search for none.
const NO_PLAY: int = -1

## The villager that chooses.
var style: SearchStyle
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
## Ranked leads on which the villager was offered a play of a type it likes.
var liked_offered: int = 0
## Ranked leads on which it was offered a liked play and took one.
var liked_taken: int = 0
## Ranked decisions whose first round was also played through SearchReference.roll.
var checked: int = 0
## Checked decisions whose first round differs from SearchReference.roll.
var differences: int = 0
## Decisions the native search could not rank.
var refused: int = 0

var _native: Object
var _check_left: int


## Returns the peasant seat the villager under test holds on the deal of `deal_seed` when a
## partner villager holds the other: the seat after the landlord on even deals, the one
## before it on odd deals.
static func tested_seat(deal_seed: int) -> int:
	return (SearchStrengthMatch.LANDLORD + 1 + posmod(deal_seed, 2)) % Seats.COUNT


## `native` is the extension's NativeSearch object. The first `check` ranked decisions are
## also compared with SearchReference.roll.
func _init(native: Object, villager: SearchStyle, check: int) -> void:
	_native = native
	style = villager
	_check_left = check
	type_counts.resize(Pattern.Type.size())


## Returns the play the villager makes for the seat to act, as SearchStrengthMatch.decide_a
## asks; `seeded` is side A's config, whose search seed the villager takes.
func decide(round_state: RoundState, table: SeatRules, seeded: BotConfig) -> BotPlay:
	var config: BotConfig = style.config.copy()
	config.search_seed = seeded.search_seed
	var seat: int = round_state.seat_to_act()
	var view: SeatView = round_state.view_for(seat)
	var started: int = Time.get_ticks_usec()
	var legal: Array[Pattern] = round_state.legal_moves()
	var bot_table: BotTable = BotTable.of_seat(table, seat)
	var ranking: PlayRanking = PlayRanking.new(view, legal, bot_table, config)
	if ranking.decided != null:
		return _taken(ranking.decided.pattern)
	var arguments: Array = PlayRanker.arguments(ranking)
	var call_started: int = Time.get_ticks_usec()
	var results: PackedInt32Array = _native.callv(_RANK, arguments)
	var finished: int = Time.get_ticks_usec()
	if not ranking.read(results, _native.call(_ROOMS)):
		refused += 1
		return _taken(ranking.policy.pattern)
	var cost: PackedInt32Array = _native.call(_COST)
	_measure(ranking, arguments, round_state)
	var chosen: int = _index_of(ranking, PlayChoice.choose(ranking))
	_tally(ranking, chosen, PlayRanking.plays_for(view, legal).size(), cost)
	_tally_room(ranking, chosen, arguments, round_state)
	prep_ms.append((call_started - started) / USEC_PER_MSEC)
	native_ms.append((finished - call_started) / USEC_PER_MSEC)
	if _check_left > 0:
		_check(ranking, arguments)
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


# `legal_count` is the plays offered before kicker variants were grouped; `cost` is what
# the library's last ranking cost.
func _tally(ranking: PlayRanking, chosen: int, legal_count: int, cost: PackedInt32Array) -> void:
	ranked += 1
	rollouts.append(ranking.rollouts())
	replays.append(cost[0])
	replayed_decisions.append(cost[1])
	played_rollouts.append(cost[2])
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
	if chosen == ranking.order()[0]:
		top_taken += 1
	if chosen == PlayRanking.POLICY:
		policy_taken += 1
	var most: int = Array(ranking.deals).max()
	if ranking.deals[_best_share(ranking)] < most:
		top_dropped += 1


# For a peasant, whether the play taken leaves room on the true hands and the room the
# ranking gave it.
func _tally_room(
	ranking: PlayRanking, chosen: int, arguments: Array, round_state: RoundState
) -> void:
	var public: PublicView = ranking.position.view.public
	if ranking.position.view.seat == public.landlord:
		return
	peasant_ranked += 1
	room_estimate_sum += ranking.rooms()[chosen]
	var hands: PackedByteArray = PackedByteArray()
	for hand: PackedByteArray in _truth(round_state):
		hands.append_array(hand)
	var flags: PackedByteArray = _native.call(
		_ROOMS_ON, arguments[0], arguments[1], arguments[2], hands
	)
	if flags.size() == ROOM_PARTS * ranking.plays.size() and flags[ROOM_PARTS * chosen] == 1:
		room_true += 1


# Adds the distance of the deals the ranking played from the true hands to `accuracy`, and
# when they were drawn by inference, that of the deals a uniform ranking would have played.
func _measure(ranking: PlayRanking, arguments: Array, round_state: RoundState) -> void:
	var count: int = ranking.deals[PlayRanking.POLICY]
	if count == 0:
		return
	var truth: Array[PackedByteArray] = _truth(round_state)
	var view: SeatView = ranking.position.view
	var played: PackedByteArray = _native.call(_PLAYED)
	var inference: PackedFloat64Array = PlayRanker.inference(ranking.position.config)
	if inference[0] <= 1.0:
		accuracy.add(view, truth, played, false)
		return
	var uniform: PackedFloat64Array = PackedFloat64Array(PlayRanker.UNIFORM)
	var worlds: PackedByteArray = _native.call(
		_DEALS, arguments[0], arguments[1], arguments[2], arguments[3], uniform, count
	)
	accuracy.add(view, truth, worlds, false)
	accuracy.add(view, truth, played, true)


func _taken(play: Pattern) -> BotPlay:
	type_counts[play.type] += 1
	return BotPlay.new(play)


# Compares one round of the library's uniform ranking, `first` deals a play with none
# protected, with SearchReference on the deals it deals.
func _check(ranking: PlayRanking, arguments: Array) -> void:
	_check_left -= 1
	checked += 1
	var position: BotPosition = ranking.position
	var first: int = position.config.weights.rank_first
	var count: int = ranking.plays.size()
	var halving: PackedInt64Array = PackedInt64Array([first * count, first, count, NO_PLAY])
	var deal: PackedInt64Array = SearchEncoding.deal(position, ranking.unseen)
	var results: PackedInt32Array = _native.call(
		_UNIFORM_RANK, arguments[0], arguments[1], arguments[2], deal, halving
	)
	var expected: PackedInt32Array = PackedInt32Array()
	expected.resize(2 * count)
	for sample: int in first:
		var hands: Array[PackedByteArray] = _reference_deal(ranking, sample)
		if hands.is_empty():
			expected.clear()
			break
		for index: int in count:
			expected[2 * index] += 1
			expected[2 * index + 1] += SearchReference.roll(
				position, hands, ranking.plays[index], BotBudget.unlimited()
			)
	if expected != results:
		differences += 1
		printerr("ranked decision %d: native first round differs from SearchReference" % checked)


# SearchReference's deal of the cards the ranking deals. A tier that does not count cards
# keeps none in its position, so the ranking's are lent to it for the deal.
static func _reference_deal(ranking: PlayRanking, sample: int) -> Array[PackedByteArray]:
	var position: BotPosition = ranking.position
	var kept: PackedByteArray = position.unseen
	position.unseen = ranking.unseen
	var hands: Array[PackedByteArray] = SearchReference.deal_unseen(position, sample)
	position.unseen = kept
	return hands


# The index of `play` among the ranking's plays: the policy's for its own play.
static func _index_of(ranking: PlayRanking, play: BotPlay) -> int:
	if play == ranking.policy:
		return PlayRanking.POLICY
	for index: int in ranking.plays.size():
		if ranking.plays[index].equals(play.pattern):
			return index
	return PlayRanking.POLICY


# The play with the best share of won deals; among equals the one with more deals.
static func _best_share(ranking: PlayRanking) -> int:
	var found: PackedFloat64Array = ranking.shares()
	var best: int = 0
	for index: int in found.size():
		if (
			found[index] > found[best]
			or (found[index] == found[best] and ranking.deals[index] > ranking.deals[best])
		):
			best = index
	return best


static func _truth(round_state: RoundState) -> Array[PackedByteArray]:
	var truth: Array[PackedByteArray] = []
	for seat: int in Seats.COUNT:
		truth.append(round_state.view_for(seat).own_counts)
	return truth
