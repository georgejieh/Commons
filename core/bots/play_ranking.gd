class_name PlayRanking
extends RefCounted
## One villager decision as a ranking of its plays: the tier's policy play first, then one
## play for each group of plays that differ only in their kickers, then a pass when
## following. Once a search fills in each play's deals, wins and room, it reads the win
## estimates from them. It makes no search itself, and holds the play at once when the
## decision needs no ranking.

## The index of the policy's play in `plays`.
const POLICY: int = 0

## The play decided without a ranking: a pass with nothing to play, a slacking bot's play,
## a play that empties the hand, or the policy's play when nothing could change it. Null
## while the ranking waits for a search's results.
var decided: BotPlay = null
## The decision's position, read with the seat's own config.
var position: BotPosition
## The tier's policy play.
var policy: BotPlay
## The plays ranked: the policy's, then one per kicker group in the order legal moves come,
## then a pass when following unless the policy passes. Empty when the play was decided.
var plays: Array[Pattern] = []
## Per-rank counts of the cards the seat has not seen, which the search deals.
var unseen: PackedByteArray = PackedByteArray()
## Deals each play was rolled out on, in the order of `plays`.
var deals: PackedInt32Array = PackedInt32Array()
## Deals on which each play's side won, in the order of `plays`.
var wins: PackedInt32Array = PackedInt32Array()
## Deals on which each play leaves room for a peasant's side, in the order of `plays`; zeros
## for the landlord.
var room_deals: PackedInt32Array = PackedInt32Array()


## Builds the decision of the seat at `view` over its `legal` moves, as `config` plays it.
func _init(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> void:
	var considered: Array[Pattern] = Bot.considered(legal)
	if considered.is_empty():
		decided = BotPlay.new(Pattern.pass_play(), BotRationale.Code.PASS_NOTHING_BEATS)
		return
	if SlackPolicy.slacks(view, config):
		decided = SlackPolicy.choose(view, considered)
		return
	var scorer: CandidateScorer = CandidateScorer.new(view.own_counts, table, config.weights)
	position = BotPosition.new(view, table, config, scorer)
	policy = Bot.by_policy(position, considered)
	plays = grouped(plays_for(view, legal), policy.pattern, scorer)
	var out: Pattern = _out_play(view)
	if out != null:
		decided = policy if out == policy.pattern else BotPlay.new(out, BotRationale.Code.GO_OUT)
		return
	if plays.size() < 2 or not PlayChoice.can_differ(self):
		decided = policy
		return
	unseen = position.unseen if not position.unseen.is_empty() else UnseenCards.from_view(view)


## Returns the plays the seat at `view` may make: the lean legal moves, as the search's
## rollouts consider them, and a pass when following.
static func plays_for(view: SeatView, legal: Array[Pattern]) -> Array[Pattern]:
	var found: Array[Pattern] = Bot.considered(legal).duplicate()
	if view.public.current_play != null:
		found.append(Pattern.pass_play())
	return found


## Returns `policy_play` followed by one play of each group of `moves` that differ only in
## their kickers: the one `scorer` scores highest, the earlier among equals. The policy's
## play stands for its own group.
static func grouped(
	moves: Array[Pattern], policy_play: Pattern, scorer: CandidateScorer
) -> Array[Pattern]:
	var found: Array[Pattern] = [policy_play]
	var slots: Dictionary[String, int] = {_group(policy_play): POLICY}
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


## Returns true if a play's lead over the policy's play, in wins on the same `finished`
## deals, outranks it by `margin`, a share of the deals.
static func clears_margin(lead: int, finished: int, margin: float) -> bool:
	return lead > 0 and lead >= ceili(finished * margin)


## Reads a search's results: two integers per play, the deals it was rolled out on and the
## deals its side won, and `room_counts`, three integers per play of which the first is the
## deals with room. Returns false, reading nothing, when the counts do not fit the plays.
func read(results: PackedInt32Array, room_counts: PackedInt32Array) -> bool:
	var count: int = plays.size()
	if results.size() != 2 * count or room_counts.size() != 3 * count:
		return false
	deals.resize(count)
	wins.resize(count)
	room_deals.resize(count)
	for index: int in count:
		deals[index] = results[2 * index]
		wins[index] = results[2 * index + 1]
		room_deals[index] = room_counts[3 * index]
	return true


## Returns each play's share of won deals, 0 for a play never rolled out.
func shares() -> PackedFloat64Array:
	return _per_deal(wins)


## Returns each play's room: the share of its deals on which it leaves room for a peasant's
## side, 0 for a play never rolled out.
func rooms() -> PackedFloat64Array:
	return _per_deal(room_deals)


## Returns each play's win estimate: its share of won deals, lowered so that no play dropped
## in a halving stands above one that outlasted it, and no play stands above the policy's
## unless the seat's tier takes stronger plays and it beats the policy's by the margin in
## the weights. A play dropped early has a share of fewer deals, so its share is noisier.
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


## Returns the rollouts the ranking gave its plays, a deal given twice counted twice.
func rollouts() -> int:
	var total: int = 0
	for count: int in deals:
		total += count
	return total


# The first play that empties the hand, the policy's if it does; null when none does.
func _out_play(view: SeatView) -> Pattern:
	var hand_size: int = view.public.remaining[view.seat]
	if policy.pattern.card_count == hand_size:
		return policy.pattern
	for play: Pattern in plays:
		if play.card_count == hand_size:
			return play
	return null


# The policy's play survives every halving, so a play with as many deals saw the same ones.
func _outranks_policy(index: int) -> bool:
	var config: BotConfig = position.config
	if not config.takes_stronger_plays() or deals[index] != deals[POLICY]:
		return false
	var margin: float = config.weights.expert_margin
	return clears_margin(wins[index] - wins[POLICY], deals[POLICY], margin)


func _per_deal(counts: PackedInt32Array) -> PackedFloat64Array:
	var found: PackedFloat64Array = PackedFloat64Array()
	found.resize(plays.size())
	if counts.size() != plays.size():
		return found
	for index: int in plays.size():
		if deals[index] > 0:
			found[index] = float(counts[index]) / deals[index]
	return found


# Kickers never change a type's card count, so the count only tells bombs of one rank and
# different sizes apart.
static func _group(play: Pattern) -> String:
	return (
		"%d %d %d %d %d %d"
		% [
			play.type,
			play.main_rank,
			play.chain_length,
			play.card_count,
			1 if play.main_wild else 0,
			play.stand_ins()
		]
	)
